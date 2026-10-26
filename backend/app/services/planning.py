"""Owner-locked schedule/occurrence use cases shared by HTTP and ledger writes."""

import hashlib
import json
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from typing import Literal
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from psycopg.types.json import Jsonb
from pydantic import BaseModel

from app.core.errors import ApiError
from app.services.ledger import LedgerService
from app.services.planning_domain import (
    Allocation,
    Occurrence,
    PlanningInput,
    ProjectionInput,
    ScheduleRule,
    Simulation,
    SimulationInput,
    add_months,
    deterioration,
    expand,
    forecast,
)


class StoppedRule(BaseModel):
    stopped: Literal[True]


class ScheduleVersion(BaseModel):
    effective_from: date
    effective_until: date | None
    rule: ScheduleRule | StoppedRule


class Schedule(BaseModel):
    id: UUID
    versions: list[ScheduleVersion]


class SchedulePage(BaseModel):
    financial_revision: int
    items: list[Schedule]
    next_cursor: str | None


class OccurrencePage(BaseModel):
    financial_revision: int
    items: list[Occurrence]
    next_cursor: str | None


class PlanningStatus(BaseModel):
    kind: Literal["income", "expense"]
    confirmed_through: date
    no_known_schedules: bool
    unknown_details: str | None


class PlanningPage(BaseModel):
    financial_revision: int
    items: list[PlanningStatus]


class PlanningMutation(BaseModel):
    financial_revision: int
    schedule: Schedule | None = None
    deleted_id: UUID | None = None
    allocations: list[Allocation] | None = None
    planning: PlanningInput | None = None
    occurrence: Occurrence | None = None


def snapshot(c, owner):
    versions = c.execute(
        "SELECT v.* FROM schedule_versions v JOIN confirmed_schedules s ON s.id=v.schedule_id "
        "WHERE s.firebase_project_id=%s AND s.owner_uid=%s ORDER BY v.effective_from",
        owner,
    ).fetchall()
    resolutions = c.execute(
        "SELECT r.* FROM occurrence_resolutions r JOIN confirmed_schedules s ON s.id=r.schedule_id "
        "WHERE s.firebase_project_id=%s AND s.owner_uid=%s",
        owner,
    ).fetchall()
    allocations = c.execute(
        "SELECT a.schedule_id,a.occurrence_on,sum(a.amount) AS amount "
        "FROM occurrence_allocations a "
        "JOIN ledger_transactions t ON t.id=a.transaction_id "
        "WHERE t.firebase_project_id=%s AND t.owner_uid=%s AND t.deleted_at IS NULL "
        "GROUP BY a.schedule_id,a.occurrence_on",
        owner,
    ).fetchall()
    return (
        versions,
        {(r["schedule_id"], r["occurrence_on"]): r for r in resolutions},
        {(r["schedule_id"], r["occurrence_on"]): r["amount"] for r in allocations},
    )


def all_occurrences(c, owner, end):
    versions, resolutions, allocations = snapshot(c, owner)
    if not versions:
        return []
    start = min(v["effective_from"] for v in versions)
    # Include original dates beyond end if explicitly rescheduled into the horizon.
    upper = max([end] + [d for (_, d), r in resolutions.items() if r["due_on"] <= end])
    return expand(versions, resolutions, allocations, start, upper)


def owned_transaction(c, owner, item_id):
    row = c.execute(
        "SELECT * FROM ledger_transactions WHERE id=%s AND firebase_project_id=%s "
        "AND owner_uid=%s AND deleted_at IS NULL",
        (item_id, *owner),
    ).fetchone()
    if row is None:
        raise ApiError(404, "NOT_FOUND", "Transaksi tidak ditemukan.")
    return row


def read_allocations(c, owner, item_id):
    owned_transaction(c, owner, item_id)
    return c.execute(
        "SELECT a.schedule_id,a.occurrence_on,a.amount::text AS amount "
        "FROM occurrence_allocations a JOIN ledger_transactions t ON t.id=a.transaction_id "
        "WHERE a.transaction_id=%s AND t.firebase_project_id=%s AND t.owner_uid=%s "
        "ORDER BY a.schedule_id,a.occurrence_on",
        (item_id, *owner),
    ).fetchall()


def replace_allocations(c, owner, tx, allocations):
    """Called inside profile lock + same DB transaction as edits and receipts."""
    if allocations is None:
        allocations = read_allocations(c, owner, tx["id"])
    values = [a.model_dump() if isinstance(a, BaseModel) else a for a in allocations]
    keys = [(a["schedule_id"], a["occurrence_on"]) for a in values]
    if (
        len(set(keys)) != len(keys)
        or sum((Decimal(a["amount"]) for a in values), Decimal(0)) > tx["amount"]
    ):
        raise ApiError(422, "INVALID_ALLOCATION", "Alokasi melebihi transaksi atau berulang.")
    old = {
        (a["schedule_id"], a["occurrence_on"]): Decimal(a["amount"])
        for a in read_allocations(c, owner, tx["id"])
    }
    c.execute("DELETE FROM occurrence_allocations WHERE transaction_id=%s", (tx["id"],))
    versions, resolutions, totals = snapshot(c, owner)
    for a in values:
        found = expand(versions, resolutions, totals, a["occurrence_on"], a["occurrence_on"])
        occurrence = next((o for o in found if o.schedule_id == a["schedule_id"]), None)
        if occurrence is None:
            raise ApiError(404, "NOT_FOUND", "Occurrence tidak ditemukan.")
        if (
            (
                occurrence.closed
                and Decimal(a["amount"])
                > old.get((a["schedule_id"], a["occurrence_on"]), Decimal(0))
            )
            or occurrence.kind != tx["kind"]
            or Decimal(a["amount"]) + Decimal(occurrence.allocated) > Decimal(occurrence.amount)
        ):
            raise ApiError(422, "INVALID_ALLOCATION", "Arah atau sisa occurrence tidak sesuai.")
        c.execute(
            "INSERT INTO occurrence_allocations(transaction_id,schedule_id,occurrence_on,amount) "
            "VALUES (%s,%s,%s,%s)",
            (tx["id"], a["schedule_id"], a["occurrence_on"], Decimal(a["amount"])),
        )


class PlanningService(LedgerService):
    def schedules(self, identity, cursor=None, limit=50):
        def read(c, p, owner):
            rows = c.execute(
                "SELECT id FROM confirmed_schedules WHERE firebase_project_id=%s AND owner_uid=%s "
                "AND (%s::uuid IS NULL OR id>%s::uuid) ORDER BY id LIMIT %s",
                (*owner, cursor, cursor, limit + 1),
            ).fetchall()
            return SchedulePage(
                financial_revision=p["financial_revision"],
                items=[self.schedule(c, owner, r["id"]) for r in rows[:limit]],
                next_cursor=str(rows[limit - 1]["id"]) if len(rows) > limit else None,
            )

        return self.run(identity, read)

    @staticmethod
    def schedule(c, owner, sid):
        found = c.execute(
            "SELECT id FROM confirmed_schedules WHERE id=%s AND "
            "firebase_project_id=%s AND owner_uid=%s",
            (sid, *owner),
        ).fetchone()
        if not found:
            raise ApiError(404, "NOT_FOUND", "Jadwal tidak ditemukan.")
        rows = c.execute(
            "SELECT effective_from,effective_until,rule FROM schedule_versions "
            "WHERE schedule_id=%s ORDER BY effective_from",
            (sid,),
        ).fetchall()
        return Schedule(id=sid, versions=rows)

    def planning(self, identity):
        return self.run(
            identity,
            lambda c, p, o: PlanningPage(
                financial_revision=p["financial_revision"],
                items=c.execute(
                    "SELECT "
                    "kind,confirmed_through,no_known_schedules,unknown_details "
                    "FROM planning_status WHERE firebase_project_id=%s AND "
                    "owner_uid=%s ORDER BY kind",
                    o,
                ).fetchall(),
            ),
        )

    def occurrences(self, identity, start, end, cursor=0, limit=50):
        if start > end or (end - start).days > 366:
            raise ApiError(422, "INVALID_PERIOD", "Rentang maksimum 367 tanggal.")

        def read(c, p, o):
            rows = [r for r in all_occurrences(c, o, end) if start <= r.due_on <= end]
            return OccurrencePage(
                financial_revision=p["financial_revision"],
                items=rows[cursor : cursor + limit],
                next_cursor=str(cursor + limit) if len(rows) > cursor + limit else None,
            )

        return self.run(identity, read)

    def allocations(self, identity, txid):
        return self.run(
            identity,
            lambda c, p, o: PlanningMutation(
                financial_revision=p["financial_revision"], allocations=read_allocations(c, o, txid)
            ),
        )

    def project(self, identity, body: ProjectionInput):
        def read(c, p, o):
            self.revision(p, body.expected_revision)
            now = datetime.now(UTC)
            today = now.astimezone(ZoneInfo(p["timezone"])).date()
            end = (
                today + timedelta(days=30)
                if body.horizon == "30d"
                else add_months(today, int(body.horizon[:-1]))
            )
            ledger = c.execute(
                "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
                "AND owner_uid=%s AND deleted_at IS NULL",
                o,
            ).fetchall()
            occurrences = all_occurrences(c, o, end)
            planning = c.execute(
                "SELECT * FROM planning_status WHERE firebase_project_id=%s AND owner_uid=%s", o
            ).fetchall()
            baseline = forecast(p, ledger, occurrences, planning, now, body.horizon)
            if not isinstance(body, SimulationInput):
                return baseline
            scenario = forecast(p, ledger, occurrences, planning, now, body.horizon, body)
            # D07 is explicitly a 30-day comparison regardless of display horizon.
            before30 = forecast(p, ledger, occurrences, planning, now, "30d")
            purchase30 = body.model_copy(
                update={
                    "monthly_reduction": None,
                    "schedule_id": None,
                    **(
                        {"purchase_on": None, "purchase_amount": None}
                        if body.purchase_on and body.purchase_on > today + timedelta(days=30)
                        else {}
                    ),
                }
            )
            after30 = forecast(
                p,
                ledger,
                scenario.occurrences + scenario.unresolved,
                planning,
                now,
                "30d",
                purchase30,
            )
            proposal = None
            if body.monthly_reduction is not None:
                latest = self.schedule(c, o, body.schedule_id).versions[-1].rule
                if (
                    isinstance(latest, ScheduleRule)
                    and latest.repeat == "monthly"
                    and latest.kind == "expense"
                ):
                    proposed_amount = Decimal(latest.amount) - Decimal(body.monthly_reduction)
                    if proposed_amount > 0:
                        proposal = latest.model_copy(
                            update={"amount": format(proposed_amount, ".2f")}
                        )
            return Simulation(
                schedule_edit=proposal,
                financial_revision=p["financial_revision"],
                baseline=baseline,
                scenario=scenario,
                ending_delta=format(
                    Decimal(scenario.ending_balance) - Decimal(baseline.ending_balance), ".2f"
                ),
                minimum_delta=format(
                    Decimal(scenario.minimum_balance) - Decimal(baseline.minimum_balance), ".2f"
                ),
                deterioration=deterioration(before30, after30),
            )

        return self.run(identity, read)

    @staticmethod
    def revision(p, expected):
        if expected != p["financial_revision"]:
            raise ApiError(409, "REVISION_STALE", "Data berubah. Muat ulang dan tinjau lagi.")

    def mutate(self, identity, key, operation, body, sid=None, occurrence_on=None):
        payload = body.model_dump(mode="json") if isinstance(body, BaseModel) else body
        digest = hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()

        def apply(c, p, o):
            receipt = c.execute(
                "SELECT * FROM financial_receipts WHERE firebase_project_id=%s "
                "AND owner_uid=%s AND operation_key=%s",
                (*o, key),
            ).fetchone()
            if receipt:
                if receipt["operation"] != operation or receipt["body_hash"] != digest:
                    raise ApiError(409, "KEY_CONFLICT", "Kunci operasi telah digunakan.")
                return PlanningMutation.model_validate(receipt["result"])
            self.revision(p, payload["expected_revision"])
            from app.services.warnings import reconcile_warnings, warning_snapshot

            now = datetime.now(UTC)
            before = warning_snapshot(c, p, o, now)
            tomorrow = now.astimezone(ZoneInfo(p["timezone"])).date() + timedelta(days=1)
            result = PlanningMutation(financial_revision=p["financial_revision"] + 1)
            if operation == "planning":
                if not body.no_known_schedules and not body.unknown_details:
                    known = [
                        r
                        for r in all_occurrences(c, o, body.confirmed_through)
                        if r.kind == body.kind and not r.closed and r.due_on >= tomorrow
                    ]
                    if not known:
                        raise ApiError(
                            422,
                            "EMPTY_NOT_ZERO",
                            "Konfirmasi tanpa jadwal atau catat data belum diketahui.",
                        )
                if body.no_known_schedules:
                    active = [
                        r
                        for r in all_occurrences(c, o, body.confirmed_through)
                        if r.kind == body.kind and not r.closed and r.due_on >= tomorrow
                    ]
                    if active:
                        raise ApiError(
                            422, "KNOWN_SCHEDULES", "Ada jadwal yang diketahui dalam cakupan."
                        )
                c.execute(
                    "INSERT INTO "
                    "planning_status(firebase_project_id,owner_uid,kind,confirmed_through,no_known_schedules,unknown_details)"
                    " VALUES (%s,%s,%s,%s,%s,%s) ON CONFLICT "
                    "(firebase_project_id,owner_uid,kind) DO UPDATE SET "
                    "confirmed_through=EXCLUDED.confirmed_through,no_known_schedules=EXCLUDED.no_known_schedules,unknown_details=EXCLUDED.unknown_details",
                    (
                        *o,
                        body.kind,
                        body.confirmed_through,
                        body.no_known_schedules,
                        body.unknown_details,
                    ),
                )
                result.planning = body
            elif operation.startswith("allocations:"):
                tx = owned_transaction(c, o, sid)
                replace_allocations(c, o, tx, body.allocations)
                result.allocations = [
                    Allocation.model_validate(a) for a in read_allocations(c, o, sid)
                ]
            elif operation.startswith("resolve:"):
                self.schedule(c, o, sid)
                versions, resolutions, totals = snapshot(c, o)
                found = expand(versions, resolutions, totals, occurrence_on, occurrence_on)
                occ = next((r for r in found if r.schedule_id == sid), None)
                if occ is None:
                    raise ApiError(404, "NOT_FOUND", "Occurrence tidak ditemukan.")
                c.execute(
                    "INSERT INTO "
                    "occurrence_resolutions(schedule_id,occurrence_on,due_on,closed,reason)"
                    " VALUES (%s,%s,%s,%s,%s) ON CONFLICT "
                    "(schedule_id,occurrence_on) DO UPDATE SET "
                    "due_on=EXCLUDED.due_on,closed=EXCLUDED.closed,reason=EXCLUDED.reason",
                    (sid, occurrence_on, body.due_on, body.closed, body.reason),
                )
                occ.due_on, occ.closed, occ.reason = body.due_on, body.closed, body.reason
                occ.remaining = (
                    "0.00"
                    if body.closed
                    else format(Decimal(occ.amount) - Decimal(occ.allocated), ".2f")
                )
                result.occurrence = occ
            else:
                create = operation == "schedule:create"
                target = uuid4() if create else sid
                if create:
                    c.execute(
                        "INSERT INTO "
                        "confirmed_schedules(id,firebase_project_id,owner_uid) "
                        "VALUES (%s,%s,%s)",
                        (target, *o),
                    )
                else:
                    self.schedule(c, o, target)
                rule = {k: v for k, v in payload.items() if k != "expected_revision"}
                stopped = operation.startswith("stop:")
                if stopped:
                    rule = {"stopped": True}
                effective = min(tomorrow, body.first_on) if create else tomorrow
                _, prior_resolutions, _ = snapshot(c, o)
                # A future identity moved into an already-due obligation must never
                # disappear through a recurrence edit/stop. Review/close it first.
                for (resolved_sid, original), resolution in prior_resolutions.items():
                    if (
                        resolved_sid == target
                        and original >= effective
                        and resolution["due_on"] < tomorrow
                        and not resolution["closed"]
                    ):
                        raise ApiError(
                            422,
                            "DUE_RESOLUTION",
                            "Tinjau occurrence jatuh tempo sebelum mengubah jadwal.",
                        )
                # Existing versions remain authoritative through today. A pending version
                # for tomorrow may be reviewed again before it ever becomes effective.
                c.execute(
                    "DELETE FROM schedule_versions WHERE schedule_id=%s AND effective_from>=%s",
                    (target, effective),
                )
                c.execute(
                    "UPDATE schedule_versions SET effective_until=%s WHERE "
                    "schedule_id=%s AND (effective_until IS NULL OR "
                    "effective_until>=%s)",
                    (effective - timedelta(days=1), target, effective),
                )
                c.execute(
                    "INSERT INTO "
                    "schedule_versions(schedule_id,effective_from,rule) VALUES "
                    "(%s,%s,%s)",
                    (target, effective, Jsonb(rule)),
                )
                versions, resolutions, totals = snapshot(c, o)
                for (allocated_sid, day), amount in totals.items():
                    if allocated_sid != target or day < effective:
                        continue
                    new = expand(versions, resolutions, totals, day, day)
                    occurrence = next((r for r in new if r.schedule_id == target), None)
                    if occurrence is None or Decimal(occurrence.amount) < amount:
                        raise ApiError(
                            422,
                            "ALLOCATED_OCCURRENCE",
                            "Lepaskan alokasi sebelum mengubah occurrence ini.",
                        )
                    tx_kinds = c.execute(
                        "SELECT t.kind FROM occurrence_allocations a JOIN "
                        "ledger_transactions t ON t.id=a.transaction_id WHERE "
                        "a.schedule_id=%s AND a.occurrence_on=%s AND "
                        "t.firebase_project_id=%s AND t.owner_uid=%s AND "
                        "t.deleted_at IS NULL",
                        (target, day, *o),
                    ).fetchall()
                    if any(t["kind"] != occurrence.kind for t in tx_kinds):
                        raise ApiError(422, "ALLOCATED_OCCURRENCE", "Arah realisasi tidak sesuai.")
                c.execute(
                    "DELETE FROM planning_status WHERE firebase_project_id=%s AND"
                    " owner_uid=%s AND no_known_schedules",
                    o,
                )
                if stopped:
                    result.deleted_id = target
                else:
                    result.schedule = self.schedule(c, o, target)
            c.execute(
                "UPDATE account_profiles SET "
                "financial_revision=financial_revision+1 WHERE "
                "firebase_project_id=%s AND owner_uid=%s",
                o,
            )
            updated = {**p, "financial_revision": result.financial_revision}
            reconcile_warnings(c, updated, o, now, before, financial_change=True)
            c.execute(
                "INSERT INTO "
                "financial_receipts(firebase_project_id,owner_uid,operation_key,operation,body_hash,result)"
                " VALUES (%s,%s,%s,%s,%s,%s)",
                (*o, key, operation, digest, Jsonb(result.model_dump(mode="json"))),
            )
            return result

        return self.run(identity, apply)
