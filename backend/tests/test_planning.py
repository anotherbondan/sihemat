import json
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from pathlib import Path
from uuid import uuid4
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
    Allocation,
    PlanningInput,
    ProjectionInput,
    ResolutionInput,
    ScheduleInput,
    SimulationInput,
    add_months,
    dates,
    deterioration,
    expand,
    forecast,
)


def rule(**kw):
    return dict(
        kind="expense",
        amount="600000.00",
        first_on="2026-01-31",
        repeat="monthly",
        end_on=None,
        source="synthetic rent",
        uncertainty=None,
        **kw,
    )


def test_calendar_anchor_leap_and_horizon():
    assert list(dates(rule(), date(2026, 1, 1), date(2026, 3, 31))) == [
        date(2026, 1, 31),
        date(2026, 2, 28),
        date(2026, 3, 31),
    ]
    leap = {**rule(), "first_on": "2024-01-31"}
    assert list(dates(leap, date(2024, 2, 1), date(2024, 3, 31))) == [
        date(2024, 2, 29),
        date(2024, 3, 31),
    ]
    assert add_months(date(2026, 1, 31), 3) == date(2026, 4, 30)
    assert add_months(date(2026, 2, 1), 3) != date(2026, 2, 1) + timedelta(days=90)
    for repeat, expected in [("once", 1), ("daily", 31), ("weekly", 5)]:
        assert (
            len(list(dates({**rule(), "repeat": repeat}, date(2026, 1, 31), date(2026, 3, 2))))
            == expected
        )


def pure_basis():
    p = dict(
        opening_balance=Decimal("2000000.00"),
        opening_at=datetime(2026, 1, 1, tzinfo=UTC),
        safe_balance=Decimal("1000000.00"),
        timezone="Asia/Jakarta",
        financial_revision=7,
    )
    sid = uuid4()
    versions = [
        dict(schedule_id=sid, effective_from=date(2026, 1, 1), effective_until=None, rule=rule())
    ]
    occurrences = expand(
        versions,
        {},
        {(sid, date(2026, 1, 31)): Decimal("100000.00")},
        date(2026, 1, 1),
        date(2027, 2, 1),
    )
    ledger = [
        dict(
            amount=Decimal("100000.00"),
            kind="expense",
            occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
        )
    ]
    planning = [
        dict(kind=k, confirmed_through=date(2027, 12, 31), unknown_details=None)
        for k in ("income", "expense")
    ]
    return p, sid, occurrences, ledger, planning


def test_independent_reconciliation_simulation_and_risk_fixture():
    fixture = json.loads(
        (Path(__file__).resolve().parents[2] / "contracts/examples/planning-v0.1.json").read_text()
    )
    p, sid, occ, ledger, planning = pure_basis()
    now = datetime(2026, 1, 30, 17, tzinfo=UTC)  # Jan 31 in Jakarta; Jan31 unresolved.
    conditional = forecast(p, ledger, occ, planning, now, "3m")
    assert conditional.status == "needs_review"
    assert conditional.forecast_below_safe is None and len(conditional.unresolved) == 1
    assert conditional.ends_on == date(2026, 4, 30)
    # Move partially realized Jan31 to tomorrow without changing identity.
    occ[0].due_on = date(2026, 2, 1)
    baseline = forecast(p, ledger, occ, planning, now, "3m")
    assert baseline.status == "complete"
    assert baseline.minimum_on == min(baseline.timeline, key=lambda d: Decimal(d.balance)).on
    assert baseline.maximum_on == max(baseline.timeline, key=lambda d: Decimal(d.balance)).on
    assert baseline.timeline[0].daily_change == "-500000.00"
    for key, value in fixture["expected_baseline"].items():
        assert getattr(baseline, key) == value
    purchase = SimulationInput(
        expected_revision=7, horizon="3m", purchase_amount="500000.00", purchase_on=date(2026, 2, 1)
    )
    scenario = forecast(p, ledger, occ, planning, now, "3m", purchase)
    assert scenario.ending_balance == fixture["purchase_ending"]
    reduction = SimulationInput(
        expected_revision=7, horizon="3m", schedule_id=sid, monthly_reduction="200000.00"
    )
    scenario = forecast(p, ledger, occ, planning, now, "3m", reduction)
    assert scenario.ending_balance == fixture["reduction_ending"]
    assert occ[0].remaining == "500000.00"  # original untouched
    assert forecast(p, ledger, occ, [], now, "30d").forecast_below_safe is None
    p["safe_balance"] = None
    assert forecast(p, ledger, occ, planning, now, "30d").current_below_safe is None


def test_d07_comparable_basis_strict_equality_and_future_minimum():
    p, sid, occ, ledger, planning = pure_basis()
    now = datetime(2026, 1, 29, 17, tzinfo=UTC)
    p["safe_balance"] = Decimal("1400000.00")
    before = forecast(p, ledger, occ, planning, now, "30d")
    assert before.first_below_safe == date(2026, 2, 28)  # Jan31 balance equals threshold.
    after = forecast(
        p,
        ledger,
        occ,
        planning,
        now,
        "30d",
        SimulationInput(
            expected_revision=7,
            horizon="30d",
            purchase_amount="500000.00",
            purchase_on=date(2026, 1, 31),
        ),
    )
    assert deterioration(before, after) == "deteriorated"
    assert deterioration(after, after) == "unchanged"
    assert (
        deterioration(before, after.model_copy(update={"as_of": now + timedelta(seconds=1)}))
        == "needs_review"
    )
    assert (
        deterioration(before, after.model_copy(update={"status": "needs_review"})) == "needs_review"
    )
    p["opening_balance"] = Decimal("-1.00")
    out = forecast(p, [], [], planning, now, "30d")
    assert out.minimum_balance == "-1.00"
    # Future minimum excludes current balance when income arrives tomorrow.
    occ[0].kind = "income"
    occ[0].due_on = date(2026, 1, 31)
    assert forecast(p, [], occ, planning, now, "30d").minimum_balance == "-100001.00"


def anchor(settings, owner):
    LedgerService(settings).write(
        owner,
        "anchor",
        "onboarding",
        OpeningInput(
            expected_revision=0,
            opening_balance="2000000.00",
            opening_at=datetime(2026, 1, 1, tzinfo=UTC),
            safe_balance="1000000.00",
        ),
    )


@pytest.mark.integration
def test_planning_atomic_lifecycle_isolation_receipts_and_read_only(account_database):
    s = PlanningService(account_database)
    ledger_service = LedgerService(account_database)
    owner = Identity("demo-hebat", "synthetic-a")
    anchor(account_database, owner)
    today = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date()
    tomorrow = today + timedelta(days=1)
    body = ScheduleInput(expected_revision=1, **{**rule(), "first_on": tomorrow.isoformat()})
    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(
            pool.map(lambda _: s.mutate(owner, "schedule", "schedule:create", body), range(4))
        )
    assert all(r == results[0] for r in results)
    sid = results[0].schedule.id
    for kind, rev in [("income", 2), ("expense", 3)]:
        s.mutate(
            owner,
            "coverage-" + kind,
            "planning",
            PlanningInput(
                expected_revision=rev,
                kind=kind,
                confirmed_through=add_months(today, 12),
                no_known_schedules=kind == "income",
            ),
        )
    allocation = Allocation(schedule_id=sid, occurrence_on=tomorrow, amount="100000.00")
    txbody = TransactionInput(
        expected_revision=4,
        amount="150000.00",
        kind="expense",
        occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
        allocations=[allocation],
    )
    tx = ledger_service.write(owner, "tx", "create", txbody).transaction
    projection = s.project(owner, ProjectionInput(expected_revision=5, horizon="3m"))
    assert (
        projection.recorded_balance == "1850000.00"
        and projection.occurrences[0].remaining == "500000.00"
    )
    assert projection.ending_balance == "150000.00"  # actual150k + planned500k+600k+600k
    for other in (Identity("demo-hebat", "synthetic-b"), Identity("other", "synthetic-a")):
        assert s.schedules(other).items == []
        with pytest.raises(ApiError) as e:
            s.allocations(other, tx.id)
        assert e.value.status == 404

    def db_state():
        with database_connection(account_database) as c:
            return [
                c.execute("SELECT row_to_json(t)::text FROM " + table + " t ORDER BY 1").fetchall()
                for table in [
                    "account_profiles",
                    "ledger_transactions",
                    "confirmed_schedules",
                    "schedule_versions",
                    "occurrence_allocations",
                    "occurrence_resolutions",
                    "financial_receipts",
                    "planning_status",
                ]
            ]

    before = db_state()
    simulated = s.project(
        owner,
        SimulationInput(
            expected_revision=5, horizon="3m", purchase_amount="500000.00", purchase_on=tomorrow
        ),
    )
    assert simulated.scenario.ending_balance == "-350000.00"
    assert (
        s.project(
            owner,
            SimulationInput(
                expected_revision=5, horizon="3m", schedule_id=sid, monthly_reduction="200000.00"
            ),
        ).scenario.ending_balance
        == "750000.00"
    )
    proposed = s.project(
        owner,
        SimulationInput(
            expected_revision=5, horizon="3m", schedule_id=sid, monthly_reduction="200000.00"
        ),
    )
    assert proposed.schedule_edit.amount == "400000.00"
    assert before == db_state()
    with pytest.raises(ApiError):
        s.mutate(owner, "stop-blocked", f"stop:{sid}", {"expected_revision": 5}, sid)
    assert s.schedules(owner).financial_revision == 5
    bad = txbody.model_copy(update={"expected_revision": 5, "amount": "99999.00"})
    with pytest.raises(ApiError):
        ledger_service.write(owner, "bad-edit", f"update:{tx.id}", bad, tx.id)
    assert ledger_service.list(owner).items[0].amount == "150000.00"
    ledger_service.write(owner, "delete", f"delete:{tx.id}", {"expected_revision": 5}, tx.id)
    assert (
        s.project(owner, ProjectionInput(expected_revision=6, horizon="3m"))
        .occurrences[0]
        .remaining
        == "600000.00"
    )
    assert ledger_service.write(owner, "tx", "create", txbody).transaction == tx  # durable replay
    s.mutate(owner, "stop", f"stop:{sid}", {"expected_revision": 6}, sid)
    assert s.project(owner, ProjectionInput(expected_revision=7, horizon="30d")).occurrences == []


@pytest.mark.integration
def test_http_review_reschedule_partial_close_and_pagination(account_database):
    owner = Identity("demo-hebat", "synthetic-a")
    anchor(account_database, owner)
    today = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date()
    with TestClient(create_app(account_database, verifier=TestTokens())) as c:
        h = {"Authorization": "Bearer synthetic-a", "Idempotency-Key": "schedule"}
        response = c.post(
            "/api/v1/schedules",
            headers=h,
            json={
                "expected_revision": 1,
                **{**rule(), "first_on": today.isoformat(), "repeat": "daily"},
            },
        )
        assert response.status_code == 200, response.text
        sid = response.json()["schedule"]["id"]
        out = c.post(
            "/api/v1/projections", headers=h, json={"expected_revision": 2, "horizon": "30d"}
        )
        assert out.json()["status"] == "needs_review" and len(out.json()["unresolved"]) == 1
        assert out.headers["cache-control"] == "no-store"
        h["Idempotency-Key"] = "resolve"
        moved = c.put(
            f"/api/v1/schedules/{sid}/occurrences/{today}",
            headers=h,
            json={
                "expected_revision": 2,
                "due_on": str(today + timedelta(days=1)),
                "closed": False,
                "reason": "confirmed later",
            },
        )
        assert moved.status_code == 200, moved.text
        assert moved.json()["occurrence"]["occurrence_on"] == str(today)
        page = c.get(
            f"/api/v1/occurrences?start={today}&end={today + timedelta(days=30)}&limit=1", headers=h
        ).json()
        assert len(page["items"]) == 1 and page["next_cursor"] == "1"
        h["Idempotency-Key"] = "close"
        assert (
            c.put(
                f"/api/v1/schedules/{sid}/occurrences/{today}",
                headers=h,
                json={
                    "expected_revision": 3,
                    "due_on": str(today),
                    "closed": True,
                    "reason": "remainder cancelled",
                },
            ).status_code
            == 200
        )
        assert (
            c.post(
                "/api/v1/projections", headers=h, json={"expected_revision": 3, "horizon": "30d"}
            ).status_code
            == 409
        )
        assert c.get("/api/v1/schedules?limit=101", headers=h).status_code == 422


@pytest.mark.integration
def test_multiple_partial_allocations_version_history_and_rollback(account_database):
    service = PlanningService(account_database)
    ledger = LedgerService(account_database)
    owner = Identity("demo-hebat", "partial")
    anchor(account_database, owner)
    today = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date()
    tomorrow = today + timedelta(days=1)
    body = ScheduleInput(
        expected_revision=1, **{**rule(), "first_on": str(today), "repeat": "daily"}
    )
    sid = service.mutate(owner, "daily", "schedule:create", body).schedule.id
    revision = 2
    ids = []
    for i, amount in enumerate(["100000.00", "200000.00"]):
        tx = ledger.write(
            owner,
            f"tx-{i}",
            "create",
            TransactionInput(
                expected_revision=revision,
                amount=amount,
                kind="expense",
                occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
                allocations=[Allocation(schedule_id=sid, occurrence_on=today, amount=amount)],
            ),
        )
        ids.append(tx.transaction.id)
        revision += 1
    occurrence = service.occurrences(owner, today, today).items[0]
    assert occurrence.remaining == "300000.00" and occurrence.allocated == "300000.00"
    # Edit without allocations preserves them; [] explicitly releases them.
    edit = TransactionInput(
        expected_revision=4,
        amount="250000.00",
        kind="expense",
        occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
    )
    ledger.write(owner, "preserve", f"update:{ids[1]}", edit, ids[1])
    assert service.allocations(owner, ids[1]).allocations[0].amount == "200000.00"
    edit.expected_revision = 5
    edit.allocations = []
    ledger.write(owner, "release", f"update:{ids[1]}", edit, ids[1])
    assert service.occurrences(owner, today, today).items[0].remaining == "500000.00"
    # Rule edits start tomorrow, preserving today's old obligation and allocation.
    changed = body.model_copy(update={"expected_revision": 6, "amount": "400000.00"})
    service.mutate(owner, "change", f"schedule:update:{sid}", changed, sid)
    occs = service.occurrences(owner, today, tomorrow).items
    assert [(o.amount, o.remaining) for o in occs] == [
        ("600000.00", "500000.00"),
        ("400000.00", "400000.00"),
    ]
    # Stop removes future only; past unpaid obligation remains visible.
    service.mutate(owner, "stop", f"stop:{sid}", {"expected_revision": 7}, sid)
    assert len(service.occurrences(owner, today, tomorrow).items) == 1
    resolution = ResolutionInput(
        expected_revision=8, due_on=tomorrow, closed=True, reason="confirmed remainder cancelled"
    )
    service.mutate(owner, "close", f"resolve:{sid}:{today}", resolution, sid, today)
    # Note edit on a closed, partially paid occurrence preserves existing allocation.
    ledger.write(
        owner,
        "closed-note",
        f"update:{ids[0]}",
        TransactionInput(
            expected_revision=9,
            amount="100000.00",
            kind="expense",
            occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
            note="reviewed",
        ),
        ids[0],
    )
    resolution.expected_revision = 10
    resolution.closed = False
    reopened = service.mutate(owner, "reopen", f"resolve:{sid}:{today}", resolution, sid, today)
    assert reopened.occurrence.remaining == "500000.00"
    assert service.occurrences(owner, tomorrow, tomorrow).items[0].occurrence_on == today
    # Receipt failure rolls back schedule versions and revision, too.
    with database_connection(account_database) as c:
        c.execute("""CREATE FUNCTION reject_planning_receipt() RETURNS trigger
          LANGUAGE plpgsql AS $$
          BEGIN RAISE EXCEPTION 'synthetic rollback'; END $$;
          CREATE TRIGGER reject_planning_receipt BEFORE INSERT ON financial_receipts
          FOR EACH ROW EXECUTE FUNCTION reject_planning_receipt();""")
    with pytest.raises(ApiError):
        service.mutate(
            owner, "rollback", "schedule:create", body.model_copy(update={"expected_revision": 11})
        )
    assert service.schedules(owner).financial_revision == 11
    assert len(service.schedules(owner).items) == 1


@pytest.mark.integration
def test_m2_preexisting_receipt_hash_and_result_are_replayed(account_database):
    import hashlib

    from psycopg.types.json import Jsonb

    owner = Identity("demo-hebat", "old-receipt")
    anchor(account_database, owner)
    # Exact pre-M4 canonical payload and stored response; no allocations key.
    old = dict(
        expected_revision=1,
        amount="17.00",
        kind="income",
        occurred_at="2026-01-02T00:00:00Z",
        category=None,
        note=None,
    )
    txid = uuid4()
    stored = dict(
        financial_revision=2,
        transaction=dict(
            id=str(txid),
            amount="17.00",
            kind="income",
            occurred_at="2026-01-02T00:00:00Z",
            category=None,
            note=None,
        ),
        onboarding=None,
        deleted_id=None,
    )
    digest = hashlib.sha256(json.dumps(old, sort_keys=True).encode()).hexdigest()
    with database_connection(account_database) as c:
        c.execute(
            "INSERT INTO financial_receipts(firebase_project_id,owner_uid,operation_key,"
            "operation,body_hash,result) VALUES (%s,%s,%s,%s,%s,%s)",
            (owner.project_id, owner.uid, "m2", "create", digest, Jsonb(stored)),
        )
    service = LedgerService(account_database)
    assert (
        service.write(owner, "m2", "create", TransactionInput(**old)).model_dump(mode="json")
        == stored
    )
    assert service.list(owner).items == []  # replay never creates a new transaction
    assert service.setup(owner).financial_revision == 1


def test_date_extremes_and_reduction_below_realization_rejected():
    p, sid, occ, ledger, planning = pure_basis()
    now = datetime(2026, 1, 30, tzinfo=UTC)
    with pytest.raises(ApiError):
        forecast(
            p,
            ledger,
            occ,
            planning,
            now,
            "30d",
            SimulationInput(
                expected_revision=7, horizon="30d", schedule_id=sid, monthly_reduction="600000.00"
            ),
        )
    assert forecast(p, ledger, occ, planning, now, "12m").ends_on == date(2027, 1, 30)
    assert forecast(p, ledger, occ, planning, now, "6m").ends_on == date(2026, 7, 30)


@pytest.mark.integration
def test_explicit_empty_and_unknown_coverage_and_cross_owner_mutations(account_database):
    s = PlanningService(account_database)
    owner = Identity("demo-hebat", "coverage")
    anchor(account_database, owner)
    today = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date()
    end = add_months(today, 12)
    empty = PlanningInput(
        expected_revision=1, kind="income", confirmed_through=end, no_known_schedules=False
    )
    with pytest.raises(ApiError) as e:
        s.mutate(owner, "missing-empty", "planning", empty)
    assert e.value.code == "EMPTY_NOT_ZERO"
    for kind, revision in [("income", 1), ("expense", 2)]:
        s.mutate(
            owner,
            kind,
            "planning",
            PlanningInput(
                expected_revision=revision,
                kind=kind,
                confirmed_through=end,
                no_known_schedules=True,
            ),
        )
    complete = s.project(owner, ProjectionInput(expected_revision=3, horizon="12m"))
    assert complete.status == "complete" and complete.forecast_below_safe is False
    assert s.setup(owner).missing_setup_fields == ["warning_preferences"]
    unknown = PlanningInput(
        expected_revision=3,
        kind="income",
        confirmed_through=end,
        no_known_schedules=False,
        unknown_details="grant amount and date unknown",
    )
    s.mutate(owner, "unknown", "planning", unknown)
    result = s.project(owner, ProjectionInput(expected_revision=4, horizon="30d"))
    assert result.status == "needs_review" and result.forecast_below_safe is None
    assert result.timeline and result.current_below_safe is False
    assert "income_schedules" in s.setup(owner).missing_setup_fields
    body = ScheduleInput(
        expected_revision=4, **{**rule(), "first_on": str(today + timedelta(days=1))}
    )
    sid = s.mutate(owner, "schedule", "schedule:create", body).schedule.id
    for other in (Identity("demo-hebat", "other"), Identity("other", "coverage")):
        anchor(account_database, other)
        for op, request in [
            (f"schedule:update:{sid}", body.model_copy(update={"expected_revision": 1})),
            (f"stop:{sid}", {"expected_revision": 1}),
        ]:
            with pytest.raises(ApiError) as error:
                s.mutate(other, "intruder", op, request, sid)
            assert error.value.status == 404
        with pytest.raises(ApiError) as error:
            s.mutate(
                other,
                "resolve",
                f"resolve:{sid}:{today}",
                ResolutionInput(expected_revision=1, due_on=today, closed=True, reason="intruder"),
                sid,
                today,
            )
        assert error.value.status == 404
    assert s.schedules(owner).financial_revision == 5


@pytest.mark.integration
def test_allocation_limits_direction_and_competing_revisions(account_database):
    service = PlanningService(account_database)
    ledger = LedgerService(account_database)
    owner = Identity("demo-hebat", "limits")
    anchor(account_database, owner)
    tomorrow = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date() + timedelta(days=1)
    body = ScheduleInput(expected_revision=1, **{**rule(), "first_on": str(tomorrow)})

    def create(i):
        try:
            return service.mutate(owner, f"compete-{i}", "schedule:create", body)
        except ApiError as error:
            return error.code

    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(create, range(4)))
    assert sum(r == "REVISION_STALE" for r in results) == 3
    sid = service.schedules(owner).items[0].id
    tx = ledger.write(
        owner,
        "actual",
        "create",
        TransactionInput(
            expected_revision=2,
            amount="700000.00",
            kind="expense",
            occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
        ),
    ).transaction
    from app.services.planning_domain import AllocationsInput

    for i, amount in enumerate(["600001.00", "700001.00"]):
        with pytest.raises(ApiError):
            service.mutate(
                owner,
                f"excess-{i}",
                f"allocations:{tx.id}",
                AllocationsInput(
                    expected_revision=3,
                    allocations=[
                        Allocation(schedule_id=sid, occurrence_on=tomorrow, amount=amount)
                    ],
                ),
                tx.id,
            )
    valid = AllocationsInput(
        expected_revision=3,
        allocations=[Allocation(schedule_id=sid, occurrence_on=tomorrow, amount="600000.00")],
    )
    service.mutate(owner, "allocate", f"allocations:{tx.id}", valid, tx.id)
    assert (
        service.project(owner, ProjectionInput(expected_revision=4, horizon="30d"))
        .occurrences[0]
        .remaining
        == "0.00"
    )
    with pytest.raises(ApiError):
        ledger.write(
            owner,
            "wrong-kind",
            f"update:{tx.id}",
            TransactionInput(
                expected_revision=4,
                amount="700000.00",
                kind="income",
                occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
            ),
            tx.id,
        )
    assert ledger.list(owner).items[0].kind == "expense"
    assert service.schedules(owner).financial_revision == 4


def test_final_inclusive_day_purchase_and_dst_calendar():
    p, _, _, _, planning = pure_basis()
    p["timezone"] = "America/New_York"
    now = datetime(2026, 11, 1, 4, 30, tzinfo=UTC)  # DST change date, local Nov1
    baseline = forecast(p, [], [], planning, now, "30d")
    assert baseline.starts_on == date(2026, 11, 2) and baseline.ends_on == date(2026, 12, 1)
    assert len(baseline.timeline) == 30
    scenario = forecast(
        p,
        [],
        [],
        planning,
        now,
        "30d",
        SimulationInput(
            expected_revision=7,
            horizon="30d",
            purchase_amount="500000.00",
            purchase_on=date(2026, 12, 1),
        ),
    )
    assert scenario.timeline[-1].balance == "1500000.00"
    assert scenario.timeline[-2].balance == "2000000.00"
    with pytest.raises(ApiError):
        forecast(
            p,
            [],
            [],
            planning,
            now,
            "30d",
            SimulationInput(
                expected_revision=7,
                horizon="30d",
                purchase_amount="500000.00",
                purchase_on=date(2026, 12, 2),
            ),
        )
    assert list(
        dates(
            {**rule(), "first_on": "9999-12-31", "repeat": "daily"},
            date(9999, 12, 31),
            date(9999, 12, 31),
        )
    ) == [date(9999, 12, 31)]


@pytest.mark.parametrize(
    "horizon,start",
    [
        ("30d", date(2026, 2, 28)),
        ("3m", date(2025, 12, 30)),
        ("6m", date(2025, 9, 30)),
        ("12m", date(2025, 3, 30)),
    ],
)
def test_history_calendar_window_and_exact_bridge(horizon, start):
    p, _, occ, ledger, planning = pure_basis()
    p["opening_at"] = datetime(2024, 1, 1, tzinfo=UTC)
    now = datetime(2026, 3, 29, 17, 30, tzinfo=UTC)  # March30 Jakarta
    ledger += [
        dict(amount=Decimal("3000000.01"), kind="expense", occurred_at=now),
        dict(amount=Decimal("999.99"), kind="income", occurred_at=now + timedelta(seconds=1)),
        dict(amount=Decimal("999.99"), kind="income", occurred_at=p["opening_at"]),
    ]
    result = forecast(p, ledger, occ, planning, now, horizon)
    assert result.history[0].on == start
    assert result.history[-1].on == date(2026, 3, 30)
    assert result.history[-1].balance == result.recorded_balance == "-1100000.01"
    assert result.history[-1].expense == "3000000.01"
    assert result.history[-1].daily_change == "-3000000.01"
    assert result.history[-2].balance == "1900000.00"
    scenario = forecast(
        p,
        ledger,
        occ,
        planning,
        now,
        horizon,
        SimulationInput(
            expected_revision=7,
            horizon=horizon,
            purchase_amount="1.00",
            purchase_on=date(2026, 3, 31),
        ),
    )
    assert scenario.history == result.history


def test_history_starts_at_anchor_and_groups_by_account_date():
    p, _, _, _, planning = pure_basis()
    p["opening_at"] = datetime(2026, 3, 30, 16, tzinfo=UTC)
    now = datetime(2026, 3, 30, 18, tzinfo=UTC)
    ledger = [
        dict(
            amount=Decimal("0.01"),
            kind="expense",
            occurred_at=datetime(2026, 3, 30, 16, 59, tzinfo=UTC),
        ),
        dict(
            amount=Decimal("0.02"), kind="income", occurred_at=datetime(2026, 3, 30, 17, tzinfo=UTC)
        ),
    ]
    result = forecast(p, ledger, [], planning, now, "12m")
    assert [(d.on, d.balance) for d in result.history] == [
        (date(2026, 3, 30), "1999999.99"),
        (date(2026, 3, 31), "2000000.01"),
    ]
    assert result.recorded_balance == result.history[-1].balance
    assert result.history[0].daily_change is None
    assert result.history[-1].daily_change == "0.02"
