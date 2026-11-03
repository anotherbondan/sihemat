"""Durable usage accounting only; spending totals never block provider calls."""

from datetime import UTC, datetime, timedelta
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
        now = datetime.now(UTC)
        attempt = uuid4()
        with database_connection(settings) as c:
            # Serialize accounting with deletion; ignore the legacy disabled flag.
            c.execute("SELECT scope FROM provider_budget WHERE scope='openrouter' FOR UPDATE")
            if c.execute(
                "SELECT 1 FROM account_deletions WHERE owner_hash=%s", (owner,)
            ).fetchone():
                raise BudgetError("Account deleted")
            c.execute(
                "UPDATE provider_reservations SET state='uncertain' WHERE "
                "state='reserved' AND expires_at<=%s",
                (now,),
            )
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
        with database_connection(self.settings) as c:
            c.execute("SELECT scope FROM provider_budget WHERE scope='openrouter' FOR UPDATE")
            row = c.execute(
                "SELECT maximum,actual FROM provider_reservations WHERE id=%s FOR UPDATE",
                (attempt,),
            ).fetchone()
            if row is None or (row[1] is not None and row[1] != actual):
                raise BudgetError("Reservation unavailable or already settled")
            c.execute(
                "UPDATE provider_reservations SET "
                "actual=%s,state='settled',settled_at=CURRENT_TIMESTAMP WHERE id=%s",
                (actual, attempt),
            )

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
            "budget_blocking": False,
        }
