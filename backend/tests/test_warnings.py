from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient
from test_profiles import TestTokens

from app.core.database import database_connection
from app.core.errors import ApiError
from app.integrations.identity import Identity
from app.main import create_app
from app.services.ledger import LedgerService, OpeningInput, TransactionInput
from app.services.planning import PlanningService
from app.services.planning_domain import (
    PlanningInput,
    ProjectionInput,
    ScheduleInput,
    SimulationInput,
)
from app.services.warnings import WarningService

pytestmark = pytest.mark.integration


def setup(settings):
    owner = Identity("demo-hebat", "synthetic-a")
    ledger = LedgerService(settings)
    now = datetime.now(UTC)
    ledger.write(
        owner,
        "opening",
        "onboarding",
        OpeningInput(
            expected_revision=0,
            opening_balance="200.00",
            safe_balance="100.00",
            opening_at=now - timedelta(days=2),
        ),
    )
    planning = PlanningService(settings)
    for revision, kind in [(1, "income"), (2, "expense")]:
        planning.mutate(
            owner,
            kind,
            "planning",
            PlanningInput(
                expected_revision=revision,
                kind=kind,
                confirmed_through=(now + timedelta(days=60)).date(),
                no_known_schedules=True,
            ),
        )
    return owner, ledger, now


def history(settings):
    with database_connection(settings) as c:
        return c.execute(
            "SELECT id,rule,resolved_at,comparison FROM warning_episodes ORDER BY opened_at,id"
        ).fetchall()


def test_atomic_episodes_retries_recovery_and_same_basis_deterioration(account_database):
    owner, ledger, now = setup(account_database)
    service = WarningService(account_database)
    assert service.refresh(owner).items == []
    body = TransactionInput(
        expected_revision=3, amount="150.00", kind="expense", occurred_at=now - timedelta(days=1)
    )
    with ThreadPoolExecutor(max_workers=4) as pool:
        receipts = list(
            pool.map(lambda _: ledger.write(owner, "expense-write", "create", body), range(4))
        )
    assert all(r == receipts[0] for r in receipts)
    rows = history(account_database)  # persisted by write, before refresh
    assert len(rows) == 3
    comparison = next(r[3] for r in rows if r[1] == "CASHFLOW_DETERIORATED")
    assert comparison["result"] == "deteriorated"
    assert comparison["before"]["as_of"] == comparison["after"]["as_of"]
    assert comparison["before"]["financial_revision"] == 3
    assert comparison["after"]["financial_revision"] == 4
    with ThreadPoolExecutor(max_workers=4) as pool:
        pages = list(pool.map(lambda _: service.refresh(owner), range(4)))
    assert all({w.id for w in page.items} == {r[0] for r in rows} for page in pages)
    ledger.write(
        owner,
        "recover",
        "create",
        TransactionInput(expected_revision=4, amount="50.00", kind="income", occurred_at=now),
    )
    assert service.refresh(owner).items == []  # equality is recovery
    assert all(r[2] is not None for r in history(account_database))
    ledger.write(
        owner,
        "reopen",
        "create",
        TransactionInput(expected_revision=5, amount="1.00", kind="expense", occurred_at=now),
    )
    assert len(history(account_database)) == 6
    assert {w.id for w in service.refresh(owner).items}.isdisjoint({r[0] for r in rows})


def test_unknown_forecast_retains_episode_and_threshold_only_is_not_deterioration(account_database):
    owner, ledger, now = setup(account_database)
    # Threshold-only change produces ordinary warnings, never deterioration.
    ledger.write(
        owner,
        "threshold",
        "onboarding",
        OpeningInput(
            expected_revision=3,
            opening_balance="200.00",
            safe_balance="300.00",
            opening_at=now - timedelta(days=2),
        ),
    )
    service = WarningService(account_database)
    assert {w.rule for w in service.refresh(owner).items} == {
        "CURRENT_BELOW_SAFE",
        "FORECAST_BELOW_SAFE",
    }
    PlanningService(account_database).mutate(
        owner,
        "unknown",
        "planning",
        PlanningInput(
            expected_revision=4,
            kind="income",
            confirmed_through=(now + timedelta(days=60)).date(),
            unknown_details="synthetic uncertainty",
            no_known_schedules=False,
        ),
    )
    page = service.refresh(owner)
    assert page.status == "needs_review"
    forecast = next(w for w in page.items if w.rule == "FORECAST_BELOW_SAFE")
    assert forecast.evaluation_status == "needs_review"
    assert len(history(account_database)) == 2


def test_owner_auth_no_anchor_and_simulation_does_not_write_warnings(account_database):
    owner, ledger, now = setup(account_database)
    planning = PlanningService(account_database)
    before = history(account_database)
    planning.project(
        owner,
        SimulationInput(
            expected_revision=3,
            horizon="30d",
            purchase_amount="500.00",
            purchase_on=(now + timedelta(days=2)).date(),
        ),
    )
    planning.project(owner, ProjectionInput(expected_revision=3, horizon="30d"))
    assert history(account_database) == before
    # Failed/stale writes leave episodes and revision untouched.
    with pytest.raises(ApiError):
        ledger.write(
            owner,
            "stale",
            "create",
            TransactionInput(expected_revision=2, amount="500.00", kind="expense", occurred_at=now),
        )
    assert history(account_database) == before
    ledger.write(
        owner,
        "private-breach",
        "create",
        TransactionInput(expected_revision=3, amount="150.00", kind="expense", occurred_at=now),
    )
    with TestClient(create_app(account_database, verifier=TestTokens())) as client:
        assert client.get("/api/v1/warnings").status_code == 401
        for token in ("synthetic-a", "synthetic-b"):
            response = client.get(
                "/api/v1/warnings?user_id=synthetic-a", headers={"Authorization": "Bearer " + token}
            )
            assert response.status_code == 200
            assert response.headers["cache-control"] == "no-store"
            if token == "synthetic-a":
                assert len(response.json()["items"]) == 3
            if token == "synthetic-b":
                assert response.json()["items"] == []
                assert response.json()["issues"] == ["opening_anchor_missing"]
    assert WarningService(account_database).refresh(Identity("other", owner.uid)).items == []


def test_warning_failure_rolls_back_financial_write_and_receipt(account_database, monkeypatch):
    import app.services.warnings as warnings

    owner, ledger, now = setup(account_database)
    body = TransactionInput(expected_revision=3, amount="150.00", kind="expense", occurred_at=now)
    real_reconcile = warnings.reconcile_warnings

    def unavailable(*args, **kwargs):
        raise RuntimeError("synthetic persistence outage")

    monkeypatch.setattr(warnings, "reconcile_warnings", unavailable)
    with pytest.raises(ApiError) as error:
        ledger.write(owner, "atomic", "create", body)
    assert error.value.status == 503
    with database_connection(account_database) as c:
        assert c.execute("SELECT count(*) FROM ledger_transactions").fetchone()[0] == 0
        assert (
            c.execute(
                "SELECT count(*) FROM financial_receipts WHERE operation_key='atomic'"
            ).fetchone()[0]
            == 0
        )
    assert ledger.setup(owner).financial_revision == 3
    monkeypatch.setattr(warnings, "reconcile_warnings", real_reconcile)
    assert ledger.write(owner, "atomic", "create", body).financial_revision == 4
    assert len(history(account_database)) == 3


def test_schedule_change_compares_complete_forecasts_and_stop_resolves(account_database):
    owner, _, now = setup(account_database)
    planning = PlanningService(account_database)
    tomorrow = now.astimezone(ZoneInfo("Asia/Jakarta")).date() + timedelta(days=1)
    body = ScheduleInput(
        expected_revision=3,
        kind="expense",
        amount="50.00",
        first_on=tomorrow,
        repeat="once",
        source="synthetic obligation",
    )
    schedule = planning.mutate(owner, "schedule", "schedule:create", body).schedule
    planning.mutate(
        owner,
        "income-schedule",
        "schedule:create",
        body.model_copy(update={"expected_revision": 4, "kind": "income", "amount": "1.00"}),
    )
    for revision, kind in [(5, "income"), (6, "expense")]:
        planning.mutate(
            owner,
            kind + "-reconfirm",
            "planning",
            PlanningInput(
                expected_revision=revision,
                kind=kind,
                confirmed_through=tomorrow + timedelta(days=60),
                no_known_schedules=False,
            ),
        )
    assert WarningService(account_database).refresh(owner).items == []
    planning.mutate(
        owner,
        "change",
        "schedule:update:" + str(schedule.id),
        body.model_copy(update={"expected_revision": 7, "amount": "150.00"}),
        schedule.id,
    )
    page = WarningService(account_database).refresh(owner)
    assert {w.rule for w in page.items} == {"FORECAST_BELOW_SAFE", "CASHFLOW_DETERIORATED"}
    planning.mutate(
        owner, "stop", "stop:" + str(schedule.id), {"expected_revision": 8}, schedule.id
    )
    assert WarningService(account_database).refresh(owner).items == []
