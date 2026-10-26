"""Persist deterministic episodes inside the caller's owner-locked transaction.

No provider or permission dependency. Unknown evidence retains an active episode
as needs_review; only factual recovery resolves it.
"""

from datetime import UTC, datetime, timedelta
from typing import Literal
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from psycopg.types.json import Jsonb
from pydantic import BaseModel

from app.services.ledger import LedgerService
from app.services.planning import all_occurrences
from app.services.planning_domain import deterioration, forecast


class Warning(BaseModel):
    id: UUID
    rule: Literal["CURRENT_BELOW_SAFE", "FORECAST_BELOW_SAFE", "CASHFLOW_DETERIORATED"]
    opened_at: datetime
    evaluated_at: datetime
    resolved_at: datetime | None
    financial_revision: int
    evaluation_status: Literal["complete", "needs_review"]
    basis: dict
    comparison: dict | None


class WarningPage(BaseModel):
    financial_revision: int
    as_of: datetime
    status: Literal["complete", "needs_review"]
    issues: list[str]
    items: list[Warning]


def warning_snapshot(c, p, owner, now):
    if p["opening_at"] is None:
        return None
    end = now.astimezone(ZoneInfo(p["timezone"])).date() + timedelta(days=30)
    ledger = c.execute(
        "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
        "AND owner_uid=%s AND deleted_at IS NULL",
        owner,
    ).fetchall()
    planning = c.execute(
        "SELECT * FROM planning_status WHERE firebase_project_id=%s AND owner_uid=%s",
        owner,
    ).fetchall()
    return forecast(p, ledger, all_occurrences(c, owner, end), planning, now, "30d")


def basis(snapshot):
    keys = (
        "as_of",
        "timezone",
        "rule_version",
        "horizon",
        "starts_on",
        "ends_on",
        "safe_balance",
        "recorded_balance",
        "first_below_safe",
        "status",
        "issues",
        "financial_revision",
    )
    data = snapshot.model_dump(mode="json")
    return {key: data[key] for key in keys}


def reconcile_warnings(c, p, owner, now, before=None, financial_change=False):
    after = warning_snapshot(c, p, owner, now)
    if after is None:
        return WarningPage(
            financial_revision=p["financial_revision"],
            as_of=now,
            status="needs_review",
            issues=["opening_anchor_missing"],
            items=[],
        )
    comparison = None
    deteriorated = None
    if financial_change and before is not None:
        result = deterioration(before, after)
        comparison = {"before": basis(before), "after": basis(after), "result": result}
        if result == "deteriorated":
            deteriorated = True
    # An existing deterioration survives unchanged/deeper breaches, and unknown data.
    if after.forecast_below_safe is False:
        deteriorated = False
    signals = {
        "CURRENT_BELOW_SAFE": after.current_below_safe,
        "FORECAST_BELOW_SAFE": after.forecast_below_safe,
        "CASHFLOW_DETERIORATED": deteriorated,
    }
    for rule, signal in signals.items():
        event_basis = comparison if rule == "CASHFLOW_DETERIORATED" and signal is True else None
        active = c.execute(
            "SELECT id FROM warning_episodes WHERE firebase_project_id=%s AND owner_uid=%s "
            "AND rule=%s AND resolved_at IS NULL",
            (*owner, rule),
        ).fetchone()
        status = "needs_review" if signal is None else "complete"
        if rule == "CASHFLOW_DETERIORATED" and after.forecast_below_safe is True:
            status = "complete"
        if active:
            c.execute(
                "UPDATE warning_episodes SET evaluated_at=%s,resolved_at=%s,financial_revision=%s,"
                "evaluation_status=%s,basis=%s,comparison=COALESCE(%s,comparison) "
                "WHERE id=%s AND firebase_project_id=%s AND owner_uid=%s",
                (
                    now,
                    now if signal is False else None,
                    p["financial_revision"],
                    status,
                    Jsonb(basis(after)),
                    Jsonb(event_basis) if event_basis else None,
                    active["id"],
                    *owner,
                ),
            )
        elif signal is True:
            wid = uuid4()
            c.execute(
                "INSERT INTO warning_episodes(id,firebase_project_id,owner_uid,rule,opened_at,"
                "evaluated_at,financial_revision,evaluation_status,basis,comparison) "
                "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                (
                    wid,
                    *owner,
                    rule,
                    now,
                    now,
                    p["financial_revision"],
                    status,
                    Jsonb(basis(after)),
                    Jsonb(event_basis) if event_basis else None,
                ),
            )
            from app.services.notifications import enqueue_new

            enqueue_new(c, p, owner, wid, rule, now)
    rows = c.execute(
        "SELECT * FROM warning_episodes WHERE firebase_project_id=%s AND owner_uid=%s "
        "AND resolved_at IS NULL ORDER BY opened_at,id",
        owner,
    ).fetchall()
    return WarningPage(
        financial_revision=p["financial_revision"],
        as_of=now,
        status="needs_review" if after.safe_balance is None else after.status,
        issues=after.issues + (["safe_balance_missing"] if after.safe_balance is None else []),
        items=[Warning.model_validate(row) for row in rows],
    )


class WarningService(LedgerService):
    def refresh(self, identity):
        return self.run(identity, lambda c, p, o: reconcile_warnings(c, p, o, datetime.now(UTC)))
