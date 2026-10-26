import json
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, date, datetime
from decimal import Decimal
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError
from test_profiles import TestTokens

from app.core.database import database_connection
from app.integrations.identity import Identity
from app.main import create_app
from app.services.ledger import LedgerService, OpeningInput, TransactionInput, reconcile


def test_decimal_boundaries():
    base = dict(expected_revision=0, kind="income", occurred_at="2026-01-02T00:00:00Z")
    for value in ("0.00", "-1.00", "1.001", "1000000000000000000.00", 1.0, "1e2", "01.00"):
        with pytest.raises(ValidationError):
            TransactionInput(amount=value, **base)
    assert TransactionInput(amount="999999999999999999.99", **base).amount.endswith(".99")
    for stamp in (12345678, "2026-01-01T00:00:00", "2026-01-01"):
        with pytest.raises(ValidationError):
            TransactionInput(**{**base, "occurred_at": stamp, "amount": "1.00"})


def test_selected_period_opening_and_closing_differ_from_current_balance():
    p = dict(
        opening_balance=Decimal("100.00"),
        opening_at=datetime(2026, 1, 1, tzinfo=UTC),
        safe_balance=None,
        timezone="Asia/Jakarta",
        financial_revision=3,
    )
    rows = [
        dict(
            amount=Decimal(amount),
            kind=kind,
            occurred_at=datetime(2026, month, 2, tzinfo=UTC),
            category=None,
        )
        for month, amount, kind in (
            (1, "50.00", "income"),
            (2, "20.00", "expense"),
            (3, "10.00", "income"),
        )
    ]
    result = reconcile(
        p, rows, datetime(2026, 3, 3, tzinfo=UTC), date(2026, 2, 1), date(2026, 2, 28)
    )
    assert result.recorded_balance == "140.00"
    assert result.period_opening_balance == "150.00"
    assert result.period_closing_balance == "130.00"
    assert result.income == "0.00" and result.expense == "20.00"
    assert result.partial_coverage is False


def test_shared_synthetic_fixture():
    fixture = json.loads(
        (Path(__file__).resolve().parents[2] / "contracts/examples/ledger-v0.1.json").read_text()
    )
    opening = OpeningInput(**fixture["opening"])
    rows = []
    for name in ("income", "expense"):
        tx = TransactionInput(**fixture[name])
        rows.append({**tx.model_dump(), "amount": Decimal(tx.amount)})
    result = reconcile(
        dict(
            opening_balance=Decimal(opening.opening_balance),
            opening_at=opening.opening_at,
            safe_balance=None,
            timezone="Asia/Jakarta",
            financial_revision=3,
        ),
        rows,
        datetime(2026, 1, 31, tzinfo=UTC),
    )
    for name in ("recorded_balance", "income", "expense", "financial_revision"):
        assert getattr(result, name) == fixture["expected"][name]
    assert result.partial_coverage is True and result.current_below_safe is None


@pytest.mark.integration
def test_receipt_failure_rolls_back_transaction_and_revision(account_database):
    from app.core.errors import ApiError

    service = LedgerService(account_database)
    owner = Identity("project", "rollback")
    service.write(
        owner,
        "anchor",
        "onboarding",
        OpeningInput(
            expected_revision=0, opening_balance="0.00", opening_at=datetime(2026, 1, 1, tzinfo=UTC)
        ),
    )
    body = TransactionInput(
        expected_revision=1,
        amount="1.00",
        kind="income",
        occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
    )
    with database_connection(account_database) as c:
        c.execute("""CREATE FUNCTION reject_receipt() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN RAISE EXCEPTION 'synthetic rollback'; END $$;
            CREATE TRIGGER reject_receipt BEFORE INSERT ON financial_receipts
            FOR EACH ROW EXECUTE FUNCTION reject_receipt();""")
    with pytest.raises(ApiError) as error:
        service.write(owner, "retry", "create", body)
    assert error.value.status == 503
    assert service.setup(owner).financial_revision == 1
    assert service.list(owner).items == []
    with database_connection(account_database) as c:
        c.execute("DROP TRIGGER reject_receipt ON financial_receipts")
    assert service.write(owner, "retry", "create", body).financial_revision == 2


def test_month_timezone_reconciliation_and_negative_balance():
    def stamp(s):
        return datetime.fromisoformat(s)

    p = dict(
        opening_balance=Decimal("1000000.00"),
        opening_at=stamp("2026-01-30T00:00:00Z"),
        safe_balance=Decimal("0.00"),
        timezone="Asia/Jakarta",
        financial_revision=3,
    )
    rows = [
        dict(amount=Decimal(a), kind=k, occurred_at=stamp(t), category=c)
        for a, k, t, c in [
            ("500000.00", "income", "2026-01-31T17:00:00Z", None),
            ("25000.00", "expense", "2026-01-31T17:01:00Z", "food"),
            ("2000000.00", "expense", "2026-02-02T00:00:00Z", None),
        ]
    ]
    result = reconcile(p, rows, stamp("2026-02-01T01:00:00Z"))
    assert result.recorded_balance == "1475000.00"
    assert result.period_opening_balance == "1000000.00"
    assert result.income == "500000.00" and result.expense == "25000.00"
    assert sum(Decimal(c.income) for c in result.categories) == Decimal(result.income)
    later = reconcile(p, rows, stamp("2026-02-03T00:00:00Z"))
    assert later.recorded_balance == "-525000.00" and later.current_below_safe is True
    p["safe_balance"] = Decimal("1475000.00")
    assert reconcile(p, rows, stamp("2026-02-01T01:00:00Z")).current_below_safe is False


@pytest.mark.integration
def test_ledger_http_lifecycle_and_failures(account_database):
    with TestClient(create_app(account_database, verifier=TestTokens())) as client:
        headers = {"Authorization": "Bearer synthetic-a", "Idempotency-Key": "opening"}
        opening = dict(
            expected_revision=0, opening_balance="1000000.00", opening_at="2026-01-01T00:00:00Z"
        )
        assert client.put("/api/v1/onboarding", headers=headers, json=opening).status_code == 200
        assert (
            client.get("/api/v1/onboarding", headers=headers).json()["onboarding_complete"] is False
        )
        body = dict(
            expected_revision=1,
            amount="500000.00",
            kind="income",
            occurred_at="2026-01-02T00:00:00Z",
        )
        headers["Idempotency-Key"] = "income"
        first = client.post("/api/v1/transactions", headers=headers, json=body)
        assert first.status_code == 200, first.text
        assert (
            client.post("/api/v1/transactions", headers=headers, json=body).json() == first.json()
        )
        assert (
            client.post(
                "/api/v1/transactions", headers=headers, json={**body, "amount": "1.00"}
            ).status_code
            == 409
        )
        txid = first.json()["transaction"]["id"]
        headers["Idempotency-Key"] = "expense"
        expense = {**body, "expected_revision": 2, "amount": "25000.00", "kind": "expense"}
        assert client.post("/api/v1/transactions", headers=headers, json=expense).status_code == 200
        result = client.get("/api/v1/dashboard", headers=headers)
        assert result.json()["recorded_balance"] == "1475000.00"
        assert result.headers["cache-control"] == "no-store"
        for stamp in ("2026-01-01T00:00:00Z", "2999-01-01T00:00:00Z"):
            headers["Idempotency-Key"] = stamp.replace(":", "").replace("-", "")
            assert (
                client.post(
                    "/api/v1/transactions",
                    headers=headers,
                    json={**expense, "expected_revision": 3, "occurred_at": stamp},
                ).status_code
                == 422
            )
        headers["Idempotency-Key"] = "edit"
        assert (
            client.patch(f"/api/v1/transactions/{txid}", headers=headers, json=body).status_code
            == 409
        )
        assert (
            client.patch(
                f"/api/v1/transactions/{txid}",
                headers=headers,
                json={**body, "expected_revision": 3, "amount": "1.00"},
            ).status_code
            == 200
        )
        other = {
            **headers,
            "Authorization": "Bearer synthetic-b",
            "Idempotency-Key": "other-opening",
        }
        assert client.put("/api/v1/onboarding", headers=other, json=opening).status_code == 200
        other["Idempotency-Key"] = "cross-owner"
        assert (
            client.delete(
                f"/api/v1/transactions/{txid}?expected_revision=1", headers=other
            ).status_code
            == 404
        )
        headers["Idempotency-Key"] = "delete"
        url = f"/api/v1/transactions/{txid}?expected_revision=4"
        deleted = client.delete(url, headers=headers)
        assert deleted.status_code == 200
        assert client.delete(url, headers=headers).json() == deleted.json()
        headers["Idempotency-Key"] = "income"
        assert (
            client.post("/api/v1/transactions", headers=headers, json=body).json() == first.json()
        )
        assert (
            client.get("/api/v1/dashboard", headers=headers).json()["recorded_balance"]
            == "975000.00"
        )
        headers["Idempotency-Key"] = "anchor-correction"
        assert (
            client.put(
                "/api/v1/onboarding",
                headers=headers,
                json={
                    **opening,
                    "expected_revision": 5,
                    "opening_at": "2026-01-03T00:00:00Z",
                    "confirm_anchor_correction": True,
                },
            ).status_code
            == 422
        )
        page = client.get("/api/v1/transactions?limit=1", headers=headers).json()
        assert len(page["items"]) == 1 and page["next_cursor"] is None
        assert client.get("/api/v1/transactions?limit=101", headers=headers).status_code == 422


@pytest.mark.integration
def test_concurrent_receipts_and_project_isolation(account_database):
    service = LedgerService(account_database)
    owner = Identity("project-a", "same")
    service.write(
        owner,
        "opening",
        "onboarding",
        OpeningInput(
            expected_revision=0, opening_balance="0.00", opening_at=datetime(2026, 1, 1, tzinfo=UTC)
        ),
    )
    body = TransactionInput(
        expected_revision=1,
        amount="10.00",
        kind="expense",
        occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
    )
    with ThreadPoolExecutor(max_workers=4) as executor:
        results = list(
            executor.map(lambda _: service.write(owner, "same", "create", body), range(8))
        )
    assert all(r == results[0] for r in results)
    assert service.dashboard(owner).recorded_balance == "-10.00"
    assert service.list(Identity("project-b", "same")).items == []
    with database_connection(account_database) as c:
        assert c.execute("SELECT count(*) FROM ledger_transactions").fetchone() == (1,)
        assert c.execute("SELECT count(*) FROM financial_receipts").fetchone() == (2,)
