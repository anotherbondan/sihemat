"""Confirmed calendar rules and exact, side-effect-free forecast/risk arithmetic."""

from calendar import monthrange
from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Literal
from uuid import UUID
from zoneinfo import ZoneInfo

from pydantic import BaseModel, Field, model_validator

from app.core.errors import ApiError
from app.services.ledger import Allocation, Input, Money, money

RULE_VERSION = "m4-calendar-v1"


class ScheduleRule(BaseModel):
    model_config = {"extra": "forbid"}
    kind: Literal["income", "expense"]
    amount: Money
    first_on: date
    repeat: Literal["once", "daily", "weekly", "monthly"]
    end_on: date | None = None
    category: str | None = Field(default=None, min_length=1, max_length=80)
    source: str = Field(min_length=1, max_length=500)
    uncertainty: str | None = Field(default=None, min_length=1, max_length=500)

    @model_validator(mode="after")
    def valid(self):
        if Decimal(self.amount) <= 0 or (self.end_on and self.end_on < self.first_on):
            raise ValueError("Invalid schedule amount/range")
        return self


class ScheduleInput(Input, ScheduleRule):
    pass


class PlanningInput(Input):
    kind: Literal["income", "expense"]
    confirmed_through: date
    no_known_schedules: bool
    unknown_details: str | None = Field(default=None, min_length=1, max_length=500)


class ResolutionInput(Input):
    due_on: date
    closed: bool
    reason: str = Field(min_length=1, max_length=500)


class AllocationsInput(Input):
    allocations: list[Allocation] = Field(max_length=100)


class ProjectionInput(Input):
    horizon: Literal["30d", "3m", "6m", "12m"]


class SimulationInput(ProjectionInput):
    purchase_amount: Money | None = None
    purchase_on: date | None = None
    schedule_id: UUID | None = None
    monthly_reduction: Money | None = None

    @model_validator(mode="after")
    def valid(self):
        if (self.purchase_amount is None) != (self.purchase_on is None):
            raise ValueError("Purchase amount and date required")
        if (self.schedule_id is None) != (self.monthly_reduction is None):
            raise ValueError("Schedule and reduction required")
        if self.purchase_amount is None and self.monthly_reduction is None:
            raise ValueError("Scenario required")
        for value in (self.purchase_amount, self.monthly_reduction):
            if value is not None and Decimal(value) <= 0:
                raise ValueError("Positive scenario amount required")
        return self


class Occurrence(BaseModel):
    schedule_id: UUID
    occurrence_on: date
    due_on: date
    kind: Literal["income", "expense"]
    repeat: str
    amount: str
    allocated: str
    remaining: str
    closed: bool
    reason: str | None = None
    source: str
    uncertainty: str | None


class Day(BaseModel):
    on: date
    income: str
    expense: str
    balance: str
    daily_change: str | None = None


class Projection(BaseModel):
    financial_revision: int
    as_of: datetime
    timezone: str
    rule_version: str = RULE_VERSION
    horizon: str
    starts_on: date
    ends_on: date
    recorded_balance: str
    safe_balance: str | None
    current_below_safe: bool | None
    forecast_below_safe: bool | None
    first_below_safe: date | None
    ending_balance: str
    minimum_balance: str
    minimum_on: date | None = None
    maximum_on: date | None = None
    status: Literal["complete", "needs_review"]
    issues: list[str]
    assumptions: list[str]
    occurrences: list[Occurrence]
    unresolved: list[Occurrence]
    timeline: list[Day]
    history: list[Day] = Field(default_factory=list)


class Simulation(BaseModel):
    financial_revision: int
    baseline: Projection
    scenario: Projection
    schedule_edit: ScheduleRule | None = None
    ending_delta: str
    minimum_delta: str
    deterioration: Literal["deteriorated", "unchanged", "needs_review"]


def add_months(day, months):
    index = day.year * 12 + day.month - 1 + months
    year, month = divmod(index, 12)
    return date(year, month + 1, min(day.day, monthrange(year, month + 1)[1]))


def dates(rule, start, end):
    """Seek into recurrence; monthly dates always derive from original anchor."""
    first = date.fromisoformat(rule["first_on"])
    end = min(end, date.fromisoformat(rule["end_on"])) if rule.get("end_on") else end
    repeat = rule["repeat"]
    if repeat == "once":
        if start <= first <= end:
            yield first
        return
    if repeat == "monthly":
        i = max(0, (start.year - first.year) * 12 + start.month - first.month)
        while True:
            day = add_months(first, i)
            if day > end:
                return
            if day >= start:
                yield day
            if (day.year, day.month) == (end.year, end.month):
                return
            i += 1
    else:
        step = 1 if repeat == "daily" else 7
        i = max(0, (start - first).days // step)
        day = first + timedelta(days=i * step)
        while day <= end:
            if day >= start:
                yield day
            if (end - day).days < step:
                return
            day += timedelta(days=step)


def expand(versions, resolutions, allocations, start, end):
    result = []
    for version in versions:
        rule = version["rule"]
        lower = max(start, version["effective_from"])
        upper = min(end, version["effective_until"] or end)
        if rule.get("stopped"):
            continue
        for day in dates(rule, lower, upper):
            sid = version["schedule_id"]
            resolution = resolutions.get((sid, day), {})
            allocated = allocations.get((sid, day), Decimal(0))
            amount = Decimal(rule["amount"])
            closed = resolution.get("closed", False)
            result.append(
                Occurrence(
                    schedule_id=sid,
                    occurrence_on=day,
                    due_on=resolution.get("due_on", day),
                    kind=rule["kind"],
                    repeat=rule["repeat"],
                    amount=money(amount),
                    allocated=money(allocated),
                    remaining=money(Decimal(0) if closed else amount - allocated),
                    closed=closed,
                    reason=resolution.get("reason"),
                    source=rule["source"],
                    uncertainty=rule.get("uncertainty"),
                )
            )
    return sorted(result, key=lambda x: (x.due_on, str(x.schedule_id), x.occurrence_on))


def current_risk(balance, threshold):
    return None if threshold is None else balance < threshold


def forecast_risk(timeline, threshold, complete):
    """Strict future-day predicate; unknown coverage never becomes safe=false."""
    if threshold is None or not complete:
        return None
    return any(Decimal(day.balance) < threshold for day in timeline)


def deterioration(before, after):
    basis = ("as_of", "timezone", "rule_version", "horizon", "safe_balance", "starts_on", "ends_on")
    if (
        before.status != "complete"
        or after.status != "complete"
        or before.safe_balance is None
        or before.horizon != "30d"
        or any(getattr(before, k) != getattr(after, k) for k in basis)
    ):
        return "needs_review"
    old, new = before.first_below_safe, after.first_below_safe
    return "deteriorated" if new and (old is None or new < old) else "unchanged"


def balance_history(profile, ledger, as_of, horizon):
    """Daily ledger closes, capped by the confirmed anchor; today ends at as_of."""
    zone = ZoneInfo(profile["timezone"])
    today = as_of.astimezone(zone).date()
    requested = (
        today - timedelta(days=30) if horizon == "30d" else add_months(today, -int(horizon[:-1]))
    )
    start = max(requested, profile["opening_at"].astimezone(zone).date())
    balance = profile["opening_balance"]
    totals = {}
    for row in ledger:
        if not profile["opening_at"] < row["occurred_at"] <= as_of:
            continue
        day = row["occurred_at"].astimezone(zone).date()
        amount = row["amount"]
        if day < start:
            balance += amount if row["kind"] == "income" else -amount
        else:
            daily = totals.setdefault(day, [Decimal(0), Decimal(0)])
            daily[0 if row["kind"] == "income" else 1] += amount
    result = []
    day = start
    while day <= today:
        income, expense = totals.get(day, (Decimal(0), Decimal(0)))
        balance += income - expense
        result.append(
            Day(
                on=day,
                income=money(income),
                expense=money(expense),
                balance=money(balance),
                daily_change=money(income - expense)
                if day > profile["opening_at"].astimezone(zone).date()
                else None,
            )
        )
        day += timedelta(days=1)
    return result


def forecast(
    profile, ledger, occurrences, planning, as_of, horizon, scenario=None, *, through=None
):
    if profile["opening_at"] is None:
        raise ApiError(409, "OPENING_REQUIRED", "Konfirmasi saldo awal terlebih dahulu.")
    today = as_of.astimezone(ZoneInfo(profile["timezone"])).date()
    end = today + timedelta(days=30) if horizon == "30d" else add_months(today, int(horizon[:-1]))
    if through is not None:
        if not today < through <= end:
            raise ApiError(422, "INVALID_PERIOD", "Periksa akhir periode proyeksi.")
        end = through
    balance = profile["opening_balance"] + sum(
        (r["amount"] if r["kind"] == "income" else -r["amount"])
        for r in ledger
        if profile["opening_at"] < r["occurred_at"] <= as_of
    )
    initial = balance
    unresolved = [o for o in occurrences if o.due_on <= today and Decimal(o.remaining) > 0]
    issues = []
    for kind in ("income", "expense"):
        coverage = next((p for p in planning if p["kind"] == kind), None)
        if coverage is None or coverage["confirmed_through"] < end:
            issues.append(f"{kind}_coverage_missing")
        if coverage and coverage["unknown_details"]:
            issues.append(f"{kind}_unknown: {coverage['unknown_details']}")
    if unresolved:
        issues.append("unresolved_due_occurrences")
    future = [o.model_copy(deep=True) for o in occurrences if today < o.due_on <= end]
    if scenario and scenario.monthly_reduction is not None:
        selected = [o for o in future if o.schedule_id == scenario.schedule_id]
        if not selected or any(o.kind != "expense" or o.repeat != "monthly" for o in selected):
            raise ApiError(
                422, "INVALID_REDUCTION", "Pilih jadwal pengeluaran bulanan dalam horizon."
            )
        for o in selected:
            amount = Decimal(o.amount) - Decimal(scenario.monthly_reduction)
            if amount < Decimal(o.allocated):
                raise ApiError(422, "INVALID_REDUCTION", "Pengurangan melebihi sisa rencana.")
            o.amount = money(amount)
            o.remaining = money(Decimal(0) if o.closed else amount - Decimal(o.allocated))
    if scenario and scenario.purchase_on and not today < scenario.purchase_on <= end:
        raise ApiError(
            422, "INVALID_SCENARIO_DATE", "Tanggal pembelian harus dalam horizon future."
        )
    timeline = []
    day = today + timedelta(days=1)
    while day <= end:
        income = sum(
            (Decimal(o.remaining) for o in future if o.due_on == day and o.kind == "income"),
            Decimal(0),
        )
        expense = sum(
            (Decimal(o.remaining) for o in future if o.due_on == day and o.kind == "expense"),
            Decimal(0),
        )
        if scenario and scenario.purchase_on == day:
            expense += Decimal(scenario.purchase_amount)
        balance += income - expense
        timeline.append(
            Day(
                on=day,
                income=money(income),
                expense=money(expense),
                balance=money(balance),
                daily_change=money(income - expense),
            )
        )
        day += timedelta(days=1)
    threshold = profile["safe_balance"]
    first = next(
        (d.on for d in timeline if threshold is not None and Decimal(d.balance) < threshold), None
    )
    return Projection(
        financial_revision=profile["financial_revision"],
        as_of=as_of,
        timezone=profile["timezone"],
        horizon=horizon,
        starts_on=today + timedelta(days=1),
        ends_on=end,
        recorded_balance=money(initial),
        safe_balance=money(threshold),
        current_below_safe=current_risk(initial, threshold),
        forecast_below_safe=forecast_risk(timeline, threshold, not issues),
        first_below_safe=first,
        ending_balance=money(balance),
        minimum_balance=money(min(Decimal(d.balance) for d in timeline)),
        minimum_on=min(timeline, key=lambda d: Decimal(d.balance)).on,
        maximum_on=max(timeline, key=lambda d: Decimal(d.balance)).on,
        status="needs_review" if issues else "complete",
        issues=issues,
        assumptions=[
            "Granularitas net harian; bukan jaminan saldo intraday.",
            "Hanya jadwal terkonfirmasi; realisasi mengurangi sisa rencana.",
            "Jika data belum lengkap, angka future bersyarat.",
        ]
        + (
            [f"Pembelian skenario {scenario.purchase_amount} pada {scenario.purchase_on}"]
            if scenario and scenario.purchase_on
            else []
        ),
        occurrences=future,
        unresolved=unresolved,
        timeline=timeline,
        history=balance_history(profile, ledger, as_of, horizon),
    )
