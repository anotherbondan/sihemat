"""One PostgreSQL budget lock across API/workers/restarts; never release uncertain bills."""

from datetime import UTC, datetime, timedelta
from decimal import Decimal
from hashlib import sha256
from uuid import uuid4

from app.core.database import database_connection
from app.integrations.cost_guard import BudgetError, money


def owner_hash(project, uid):
    return sha256((project + "\0" + uid).encode()).hexdigest()


class DurableBudget:
    def __init__(self, settings):
        self.settings = settings

    def reserve(self, owner, maximum):
        maximum = money(maximum, positive=True)
        settings = self.settings
        if not all(
            (settings.llm_budget_usd, settings.llm_owner_daily_usd, settings.llm_request_cap_usd)
        ):
            raise BudgetError("Live budget disabled")
        if maximum > settings.llm_request_cap_usd:
            raise BudgetError("Request cap exceeded")
        now = datetime.now(UTC)
        attempt = uuid4()
        with database_connection(settings) as c:
            disabled = c.execute(
                "SELECT disabled,retired_spend FROM provider_budget "
                "WHERE scope='openrouter' FOR UPDATE"
            ).fetchone()
            if disabled is None or disabled[0]:
                raise BudgetError("Live budget disabled")
            if c.execute(
                "SELECT 1 FROM account_deletions WHERE owner_hash=%s", (owner,)
            ).fetchone():
                raise BudgetError("Account deleted")
            c.execute(
                "UPDATE provider_reservations SET state='uncertain' WHERE "
                "state='reserved' AND expires_at<=%s",
                (now,),
            )
            total, daily = c.execute(
                "SELECT COALESCE(sum(COALESCE(actual,maximum)),0), "
                "COALESCE(sum(COALESCE(actual,maximum)) FILTER (WHERE owner_hash=%s AND"
                " reserved_on=%s),0) "
                "FROM provider_reservations WHERE scope='openrouter'",
                (owner, now.date()),
            ).fetchone()
            if (
                total + disabled[1] + maximum > settings.llm_budget_usd
                or daily + maximum > settings.llm_owner_daily_usd
            ):
                raise BudgetError("Budget exhausted")
            c.execute(
                "INSERT INTO "
                "provider_reservations(id,scope,owner_hash,reserved_on,maximum,state,expires_at)"
                " "
                "VALUES (%s,'openrouter',%s,%s,%s,'reserved',%s)",
                (attempt, owner, now.date(), maximum, now + timedelta(seconds=60)),
            )
        return attempt

    def settle(self, attempt, actual):
        actual = money(actual)
        exceeded = False
        with database_connection(self.settings) as c:
            c.execute("SELECT scope FROM provider_budget WHERE scope='openrouter' FOR UPDATE")
            row = c.execute(
                "SELECT maximum,actual FROM provider_reservations WHERE id=%s FOR UPDATE",
                (attempt,),
            ).fetchone()
            if row is None or (row[1] is not None and row[1] != actual):
                raise BudgetError("Reservation unavailable or already settled")
            exceeded = actual > row[0]
            c.execute(
                "UPDATE provider_reservations SET "
                "actual=%s,state='settled',settled_at=CURRENT_TIMESTAMP WHERE id=%s",
                (actual, attempt),
            )
            if exceeded:
                c.execute("UPDATE provider_budget SET disabled=TRUE WHERE scope='openrouter'")
        if exceeded:
            raise BudgetError("Unexpected cost; live budget disabled")

    def snapshot(self):
        with database_connection(self.settings) as c:
            spent, reserved = c.execute(
                "SELECT COALESCE(sum(actual),0),COALESCE(sum(maximum) FILTER (WHERE "
                "actual IS NULL),0) FROM provider_reservations"
            ).fetchone()
            retired = c.execute(
                "SELECT retired_spend FROM provider_budget WHERE scope='openrouter'"
            ).fetchone()[0]
        return {
            "spent_usd": str(spent + retired),
            "reserved_usd": str(reserved),
            "cap_usd": str(self.settings.llm_budget_usd or Decimal(0)),
        }
