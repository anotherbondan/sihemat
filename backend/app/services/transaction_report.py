"""Read-only monthly reporting using the ledger's existing reconciliation rules."""

from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Literal
from zoneinfo import ZoneInfo

from pydantic import BaseModel

from app.core.errors import ApiError
from app.services.ledger import Dashboard, Transaction, reconcile, transaction
from app.services.planning_domain import add_months


class ReportMonth(BaseModel):
    month: date
    income: str | None
    expense: str | None
    partial_coverage: bool


class TransactionReport(BaseModel):
    summary: Dashboard
    net_cashflow: str
    cashflow_status: Literal["surplus", "deficit", "balanced"]
    months: list[ReportMonth]
    items: list[Transaction]
    has_more: bool
    earliest_month: date
    latest_month: date


def transaction_report(profile, rows, as_of: datetime, month: date | None = None):
    zone = ZoneInfo(profile["timezone"])
    today = as_of.astimezone(zone).date()
    latest = today.replace(day=1)
    selected = month or latest
    if selected.day != 1 or selected > latest:
        raise ApiError(422, "INVALID_PERIOD", "Pilih bulan laporan yang sudah berjalan.")
    # Let the existing domain handle missing anchors and invalid historical ranges.
    summary = reconcile(
        profile, rows, as_of, selected, min(add_months(selected, 1) - timedelta(days=1), today)
    )
    earliest = profile["opening_at"].astimezone(zone).date().replace(day=1)
    months = []
    for offset in range(max(-5, -((selected.year - 1) * 12 + selected.month - 1)), 1):
        first = add_months(selected, offset)
        if first < earliest:
            months.append(
                ReportMonth(month=first, income=None, expense=None, partial_coverage=True)
            )
            continue
        end = min(add_months(first, 1) - timedelta(days=1), today)
        snapshot = reconcile(profile, rows, as_of, first, end)
        months.append(
            ReportMonth(
                month=first,
                income=snapshot.income,
                expense=snapshot.expense,
                partial_coverage=snapshot.partial_coverage,
            )
        )
    items = sorted(
        (
            r
            for r in rows
            if profile["opening_at"] < r["occurred_at"] <= as_of
            and r["occurred_at"].astimezone(zone).date().replace(day=1) == selected
        ),
        key=lambda r: (r["occurred_at"], str(r["id"])),
        reverse=True,
    )
    net = Decimal(summary.income) - Decimal(summary.expense)
    return TransactionReport(
        summary=summary,
        net_cashflow=format(net, ".2f"),
        cashflow_status="surplus" if net > 0 else "deficit" if net < 0 else "balanced",
        months=months,
        items=[transaction(r) for r in items[:20]],
        has_more=len(items) > 20,
        earliest_month=earliest,
        latest_month=latest,
    )
