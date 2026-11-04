from copy import deepcopy
from datetime import UTC, date, datetime
from decimal import Decimal
from uuid import uuid4

import pytest

from app.core.errors import ApiError
from app.integrations.identity import Identity
from app.services.ledger import LedgerService, OpeningInput, TransactionInput
from app.services.transaction_report import transaction_report


def basis():
    return dict(
        opening_balance=Decimal("100.00"),
        opening_at=datetime(2026, 1, 15, tzinfo=UTC),
        timezone="Asia/Jakarta",
        safe_balance=None,
        financial_revision=3,
    )


def row(amount, kind, at):
    return dict(
        id=uuid4(),
        amount=Decimal(amount),
        kind=kind,
        occurred_at=datetime.fromisoformat(at),
        category=None,
        note=None,
    )


def test_report_reconciles_historical_month_exactly_and_never_mutates():
    profile = basis()
    rows = [
        row("20.01", "income", "2026-01-31T16:59:59+00:00"),
        row("150.02", "expense", "2026-01-31T17:00:00+00:00"),
        row("1.00", "income", "2026-03-01T00:00:00+00:00"),
    ]
    before = deepcopy((profile, rows))
    out = transaction_report(profile, rows, datetime(2026, 3, 2, tzinfo=UTC), date(2026, 2, 1))
    assert out.summary.period_opening_balance == "120.01"
    assert out.summary.period_closing_balance == "-30.01"
    assert out.summary.recorded_balance == "-29.01"
    assert out.summary.expense == "150.02"
    assert out.net_cashflow == "-150.02" and out.cashflow_status == "deficit"
    assert out.items == [out.items[0]] and out.items[0].id == rows[1]["id"]
    assert len(out.months) == 6
    assert out.months[-2].income == "20.01" and out.months[-2].partial_coverage
    assert all(m.income is None for m in out.months[:-2])
    assert (profile, rows) == before


def test_report_empty_month_and_recent_limit_do_not_truncate_totals():
    profile = basis()
    now = datetime(2026, 3, 2, tzinfo=UTC)
    empty = transaction_report(profile, [], now)
    assert empty.summary.income == "0.00" and empty.items == []
    assert empty.net_cashflow == "0.00" and empty.cashflow_status == "balanced"
    rows = [row("1.01", "expense", "2026-03-01T00:00:00+00:00") for _ in range(21)]
    out = transaction_report(profile, rows, now)
    assert out.summary.expense == "21.21"
    assert out.net_cashflow == "-21.21"
    assert len(out.items) == 20 and out.has_more
    assert [str(t.id) for t in out.items] == sorted([str(r["id"]) for r in rows], reverse=True)[:20]


@pytest.mark.parametrize("month", [date(2026, 4, 1), date(2026, 2, 2), date(2025, 12, 1)])
def test_report_rejects_future_nonmonth_and_before_anchor(month):
    with pytest.raises(ApiError) as error:
        transaction_report(basis(), [], datetime(2026, 3, 2, tzinfo=UTC), month)
    assert error.value.code == "INVALID_PERIOD"


def test_report_calendar_leap_month_and_missing_anchor():
    profile = basis()
    profile["opening_at"] = datetime(2024, 1, 1, tzinfo=UTC)
    profile["timezone"] = "America/New_York"
    out = transaction_report(profile, [], datetime(2024, 3, 1, 4, 30, tzinfo=UTC))
    assert out.summary.period_start == date(2024, 2, 1)
    assert out.summary.period_end == date(2024, 2, 29)
    profile["opening_at"] = None
    with pytest.raises(ApiError) as error:
        transaction_report(profile, [], datetime(2026, 3, 2, tzinfo=UTC))
    assert error.value.code == "OPENING_REQUIRED"


def test_net_cashflow_surplus_keeps_exact_cents():
    out = transaction_report(
        basis(),
        [
            row("0.03", "income", "2026-03-01T00:00:00+00:00"),
            row("0.01", "expense", "2026-03-01T00:00:00+00:00"),
        ],
        datetime(2026, 3, 2, tzinfo=UTC),
    )
    assert out.net_cashflow == "0.02" and out.cashflow_status == "surplus"


@pytest.mark.integration
def test_report_owner_filters_deleted_rows_and_does_not_write(account_database):
    service = LedgerService(account_database)
    for uid in ("report-a", "report-b"):
        owner = Identity("demo-hebat", uid)
        service.write(
            owner,
            "opening",
            "onboarding",
            OpeningInput(
                expected_revision=0,
                opening_balance="100.00",
                opening_at=datetime(2026, 1, 1, tzinfo=UTC),
            ),
        )
        service.write(
            owner,
            "income",
            "create",
            TransactionInput(
                expected_revision=1,
                amount="12.34",
                kind="income",
                occurred_at=datetime.now(UTC),
            ),
        )
    owner = Identity("demo-hebat", "report-a")
    original = service.report(owner)
    assert len(original.items) == 1
    assert original.items[0].id != service.report(Identity("demo-hebat", "report-b")).items[0].id
    tx = original.items[0]
    service.write(owner, "delete", f"delete:{tx.id}", {"expected_revision": 2}, tx.id)
    out = service.report(owner)
    assert out.items == [] and out.summary.income == "0.00"
    assert service.setup(owner).financial_revision == out.summary.financial_revision == 3
