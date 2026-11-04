"""Exact ledger use cases. Profile locks serialize all confirmed financial writes."""

import hashlib
import json
import re
from datetime import UTC, date, datetime, time
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

import psycopg
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator

from app.core.database import database_connection
from app.core.errors import ApiError
from app.services.profiles import ProfileService

Money = Annotated[str, Field(pattern=r"^-?(0|[1-9][0-9]{0,17})\.[0-9]{2}$")]


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=0, strict=True)

    @field_validator("opening_at", "occurred_at", mode="before", check_fields=False)
    @classmethod
    def explicit_time(cls, value):
        if isinstance(value, datetime):
            return value
        if not isinstance(value, str) or not re.search(r"(Z|[+-]\d{2}:\d{2})$", value):
            raise ValueError("ISO timestamp with explicit offset required")
        return value


class OpeningInput(Input):
    opening_balance: Money
    opening_at: AwareDatetime
    safe_balance: Money | None = None
    confirm_anchor_correction: bool = False

    @field_validator("safe_balance")
    @classmethod
    def nonnegative(cls, value):
        if value is not None and Decimal(value) < 0:
            raise ValueError("Negative threshold")
        return value


class Allocation(BaseModel):
    model_config = ConfigDict(extra="forbid")
    schedule_id: UUID
    occurrence_on: date
    amount: Money

    @field_validator("amount")
    @classmethod
    def positive(cls, value):
        if Decimal(value) <= 0:
            raise ValueError("Positive allocation required")
        return value


class TransactionInput(Input):
    amount: Money
    kind: Literal["income", "expense"]
    occurred_at: AwareDatetime
    category: str | None = Field(default=None, min_length=1, max_length=80)
    note: str | None = Field(default=None, min_length=1, max_length=500)
    income_source: str | None = Field(default=None, min_length=1, max_length=120)
    essentiality: Literal["mandatory", "flexible", "unspecified"] | None = None
    allocations: list[Allocation] | None = Field(default=None, max_length=100)

    @field_validator("amount")
    @classmethod
    def positive(cls, value):
        if Decimal(value) <= 0:
            raise ValueError("Amount must be positive")
        return value


class Onboarding(BaseModel):
    opening_balance: str | None
    opening_at: datetime | None
    safe_balance: str | None
    timezone: str
    financial_revision: int
    onboarding_complete: bool = False
    missing_setup_fields: list[str]


class Transaction(BaseModel):
    id: UUID
    amount: str
    kind: Literal["income", "expense"]
    occurred_at: datetime
    category: str | None
    note: str | None


class Mutation(BaseModel):
    financial_revision: int
    transaction: Transaction | None = None
    onboarding: Onboarding | None = None
    deleted_id: UUID | None = None


class TransactionPage(BaseModel):
    items: list[Transaction]
    next_cursor: str | None
    financial_revision: int


class CategoryTotal(BaseModel):
    category: str | None
    income: str
    expense: str


class Dashboard(BaseModel):
    opening_balance: str
    opening_at: datetime
    recorded_balance: str
    period_opening_balance: str
    period_closing_balance: str
    income: str
    expense: str
    categories: list[CategoryTotal]
    period_start: date
    period_end: date
    coverage_start: datetime
    partial_coverage: bool
    as_of: datetime
    timezone: str
    financial_revision: int
    safe_balance: str | None
    current_below_safe: bool | None


def money(value):
    return None if value is None else format(value, ".2f")


def onboarding(row):
    missing = ["income_schedules", "expense_schedules", "warning_preferences"]
    if row["opening_at"] is None:
        missing.insert(0, "opening_anchor")
    if row["safe_balance"] is None:
        missing.append("safe_balance")
    return Onboarding(
        opening_balance=money(row["opening_balance"]),
        opening_at=row["opening_at"],
        safe_balance=money(row["safe_balance"]),
        timezone=row["timezone"],
        financial_revision=row["financial_revision"],
        missing_setup_fields=missing,
    )


def transaction(row):
    return Transaction(
        **{k: money(row[k]) if k == "amount" else row[k] for k in Transaction.model_fields}
    )


def reconcile(profile, rows, as_of, start=None, end=None):
    """Pure deterministic snapshot; periods use inclusive local calendar dates."""
    if profile["opening_at"] is None:
        raise ApiError(409, "OPENING_REQUIRED", "Konfirmasi saldo awal terlebih dahulu.")
    zone = ZoneInfo(profile["timezone"])
    today = as_of.astimezone(zone).date()
    start = start or today.replace(day=1)
    end = end or today
    if start > end or end > today:
        raise ApiError(422, "INVALID_PERIOD", "Periksa periode laporan.")
    lower = datetime.combine(start, time.min, zone)
    upper = min(datetime.combine(end, time.max, zone), as_of)
    if upper < profile["opening_at"]:
        raise ApiError(422, "INVALID_PERIOD", "Periode mendahului saldo awal.")
    opening = profile["opening_balance"]
    current, before, income, expense = opening, Decimal(0), Decimal(0), Decimal(0)
    categories = {}
    for row in rows:
        if not profile["opening_at"] < row["occurred_at"] <= as_of:
            continue
        signed = row["amount"] if row["kind"] == "income" else -row["amount"]
        current += signed
        if row["occurred_at"] < lower:
            before += signed
        elif row["occurred_at"] <= upper:
            totals = categories.setdefault(row["category"], [Decimal(0), Decimal(0)])
            if row["kind"] == "income":
                income += row["amount"]
                totals[0] += row["amount"]
            else:
                expense += row["amount"]
                totals[1] += row["amount"]
    return Dashboard(
        opening_balance=money(opening),
        opening_at=profile["opening_at"],
        recorded_balance=money(current),
        period_opening_balance=money(opening + before),
        period_closing_balance=money(opening + before + income - expense),
        income=money(income),
        expense=money(expense),
        categories=[
            CategoryTotal(category=k, income=money(v[0]), expense=money(v[1]))
            for k, v in sorted(categories.items(), key=lambda item: item[0] or "")
        ],
        period_start=start,
        period_end=end,
        coverage_start=max(lower, profile["opening_at"]),
        partial_coverage=profile["opening_at"] > lower,
        as_of=as_of,
        timezone=profile["timezone"],
        financial_revision=profile["financial_revision"],
        safe_balance=money(profile["safe_balance"]),
        current_below_safe=None
        if profile["safe_balance"] is None
        else current < profile["safe_balance"],
    )


class LedgerService:
    def __init__(self, settings):
        self.settings = settings

    def run_existing(self, identity, action):
        return self.run(identity, action, bootstrap=False)

    def run(self, identity, action, bootstrap=True):
        try:
            if bootstrap:
                ProfileService(self.settings).get(identity)
            with database_connection(self.settings) as connection:
                connection.row_factory = dict_row
                # Lock also makes multi-query reads coherent with every financial writer.
                row = connection.execute(
                    "SELECT * FROM account_profiles WHERE firebase_project_id=%s "
                    "AND owner_uid=%s FOR UPDATE",
                    (identity.project_id, identity.uid),
                ).fetchone()
                if row is None:
                    return None
                # Restored snapshots remain inaccessible until deletion-ledger replay.
                from app.integrations.durable_budget import owner_hash

                deleted = connection.execute(
                    "SELECT 1 FROM account_deletions WHERE owner_hash=%s",
                    (owner_hash(identity.project_id, identity.uid),),
                ).fetchone()
                if deleted:
                    if not bootstrap:
                        return None
                    raise ApiError(410, "ACCOUNT_DELETED", "Akun sudah dihapus.")
                if connection.execute(
                    "SELECT 1 FROM study_lifecycle WHERE firebase_project_id=%s "
                    "AND research_completed_at<=CURRENT_TIMESTAMP",
                    (identity.project_id,),
                ).fetchone():
                    return None
                return action(connection, row, (identity.project_id, identity.uid))
        except (psycopg.Error, RuntimeError):
            raise ApiError(503, "LEDGER_UNAVAILABLE", "Data sementara tidak tersedia.") from None

    @staticmethod
    def setup_view(c, p, o):
        result = onboarding(p)
        covered = c.execute(
            "SELECT kind FROM planning_status JOIN account_profiles USING "
            "(firebase_project_id,owner_uid) WHERE firebase_project_id=%s "
            "AND owner_uid=%s AND confirmed_through>=(CURRENT_TIMESTAMP AT "
            "TIME ZONE account_profiles.timezone)::date AND "
            "unknown_details IS NULL",
            o,
        ).fetchall()
        for row in covered:
            result.missing_setup_fields.remove(row["kind"] + "_schedules")
        confirmed = c.execute(
            "SELECT 1 FROM warning_preferences WHERE firebase_project_id=%s AND owner_uid=%s", o
        ).fetchone()
        if confirmed:
            result.missing_setup_fields.remove("warning_preferences")
        result.onboarding_complete = not result.missing_setup_fields
        return result

    def setup(self, identity):
        return self.run(identity, self.setup_view)

    def dashboard(self, identity, start=None, end=None):
        return self.run(
            identity,
            lambda c, p, o: reconcile(
                p,
                c.execute(
                    "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
                    "AND owner_uid=%s AND deleted_at IS NULL",
                    o,
                ).fetchall(),
                datetime.now(UTC),
                start,
                end,
            ),
        )

    def write(self, identity, key, operation, body, item_id=None):
        return self.run(identity, self.financial_command(key, operation, body, item_id))

    def report(self, identity, month=None):
        from app.services.transaction_report import transaction_report

        return self.run(
            identity,
            lambda c, p, o: transaction_report(
                p,
                c.execute(
                    "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
                    "AND owner_uid=%s AND deleted_at IS NULL",
                    o,
                ).fetchall(),
                datetime.now(UTC),
                month,
            ),
        )

    def financial_command(self, key, operation, body, item_id=None, receipt_payload=None):
        """Compose an explicit ledger write into a caller's existing locked unit of work."""
        payload = body.model_dump(mode="json") if isinstance(body, BaseModel) else body
        # M2 omitted allocations entirely: preserve existing durable request hashes.
        if isinstance(body, TransactionInput):
            for field in ("allocations", "income_source", "essentiality"):
                if field not in body.model_fields_set:
                    payload.pop(field, None)
        if receipt_payload is not None:
            payload = receipt_payload
        digest = hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()

        def apply(c, p, owner):
            receipt = c.execute(
                "SELECT * FROM financial_receipts WHERE firebase_project_id=%s "
                "AND owner_uid=%s AND operation_key=%s",
                (*owner, key),
            ).fetchone()
            if receipt:
                if receipt["operation"] != operation or receipt["body_hash"] != digest:
                    raise ApiError(409, "KEY_CONFLICT", "Kunci operasi telah digunakan.")
                return Mutation.model_validate(receipt["result"])
            if payload["expected_revision"] != p["financial_revision"]:
                raise ApiError(409, "REVISION_STALE", "Data berubah. Muat ulang dan tinjau lagi.")
            from app.services.warnings import reconcile_warnings, warning_snapshot

            now = datetime.now(UTC)
            before = warning_snapshot(c, p, owner, now)
            result = Mutation(financial_revision=p["financial_revision"] + 1)
            if operation == "onboarding":
                if body.opening_at > now:
                    raise ApiError(422, "FUTURE_OPENING", "Waktu saldo awal belum terjadi.")
                changed = p["opening_at"] is not None and (
                    p["opening_at"] != body.opening_at
                    or p["opening_balance"] != Decimal(body.opening_balance)
                )
                if changed and not body.confirm_anchor_correction:
                    raise ApiError(422, "ANCHOR_CONFIRMATION", "Konfirmasi koreksi saldo awal.")
                excluded = c.execute(
                    "SELECT 1 FROM ledger_transactions WHERE "
                    "firebase_project_id=%s AND owner_uid=%s AND deleted_at IS NULL "
                    "AND occurred_at<=%s LIMIT 1",
                    (*owner, body.opening_at),
                ).fetchone()
                if excluded:
                    raise ApiError(
                        422, "ANCHOR_EXCLUDES_TRANSACTION", "Waktu mengecualikan transaksi."
                    )
                c.execute(
                    "UPDATE account_profiles SET opening_balance=%s, opening_at=%s, "
                    "safe_balance=%s WHERE firebase_project_id=%s AND owner_uid=%s",
                    (
                        Decimal(body.opening_balance),
                        body.opening_at,
                        None if body.safe_balance is None else Decimal(body.safe_balance),
                        *owner,
                    ),
                )
            else:
                if p["opening_at"] is None:
                    raise ApiError(
                        409, "OPENING_REQUIRED", "Konfirmasi saldo awal terlebih dahulu."
                    )
                if item_id is not None:
                    found = c.execute(
                        "SELECT id FROM ledger_transactions WHERE id=%s "
                        "AND firebase_project_id=%s AND owner_uid=%s AND deleted_at IS NULL",
                        (item_id, *owner),
                    ).fetchone()
                    if found is None:
                        raise ApiError(404, "NOT_FOUND", "Transaksi tidak ditemukan.")
                if operation.startswith("delete:"):
                    c.execute(
                        "UPDATE ledger_transactions SET deleted_at=%s, updated_at=%s "
                        "WHERE id=%s AND firebase_project_id=%s AND owner_uid=%s",
                        (now, now, item_id, *owner),
                    )
                    c.execute(
                        "DELETE FROM occurrence_allocations WHERE transaction_id=%s", (item_id,)
                    )
                    result.deleted_id = item_id
                else:
                    if not p["opening_at"] < body.occurred_at <= now:
                        raise ApiError(
                            422,
                            "INVALID_TIME",
                            "Waktu harus setelah saldo awal dan tidak di masa depan.",
                        )
                    values = (
                        Decimal(body.amount),
                        body.kind,
                        body.occurred_at,
                        body.category,
                        body.note,
                    )
                    if item_id is None:
                        item_id_local = uuid4()
                        row = c.execute(
                            "INSERT INTO ledger_transactions "
                            "(amount,kind,occurred_at,category,note,id,"
                            "firebase_project_id,owner_uid) "
                            "VALUES (%s,%s,%s,%s,%s,%s,%s,%s) RETURNING *",
                            (*values, item_id_local, *owner),
                        ).fetchone()
                    else:
                        row = c.execute(
                            "UPDATE ledger_transactions SET amount=%s,kind=%s, "
                            "occurred_at=%s,category=%s,note=%s,updated_at=%s WHERE id=%s "
                            "AND firebase_project_id=%s AND owner_uid=%s RETURNING *",
                            (*values, now, item_id, *owner),
                        ).fetchone()
                    from app.services.planning import replace_allocations

                    supplied = body.allocations
                    replace_allocations(
                        c,
                        owner,
                        row,
                        None if supplied is None else supplied,
                    )
                    for field in ("income_source", "essentiality"):
                        if field in body.model_fields_set:
                            # SQL identifiers are constants from this tuple, never client text.
                            c.execute(
                                "UPDATE ledger_transactions SET " + field + "=%s WHERE id=%s "
                                "AND firebase_project_id=%s AND owner_uid=%s",
                                (getattr(body, field), row["id"], *owner),
                            )
                    result.transaction = transaction(row)
            updated = c.execute(
                "UPDATE account_profiles SET financial_revision=financial_revision+1 "
                "WHERE firebase_project_id=%s AND owner_uid=%s RETURNING *",
                owner,
            ).fetchone()
            anchor_changed = operation == "onboarding" and (
                p["opening_at"] != updated["opening_at"]
                or p["opening_balance"] != updated["opening_balance"]
            )
            reconcile_warnings(
                c,
                updated,
                owner,
                now,
                before,
                financial_change=operation != "onboarding" or anchor_changed,
            )
            if operation == "onboarding":
                result.onboarding = self.setup_view(c, updated, owner)
            c.execute(
                "INSERT INTO financial_receipts "
                "(firebase_project_id,owner_uid,operation_key,operation,body_hash,result) "
                "VALUES (%s,%s,%s,%s,%s,%s)",
                (*owner, key, operation, digest, Jsonb(result.model_dump(mode="json"))),
            )
            return result

        return apply

    def list(self, identity, start=None, end=None, category=None, cursor=None, limit=50):
        if start is not None and end is not None and start > end:
            raise ApiError(422, "INVALID_PERIOD", "Periksa periode daftar.")

        def read(c, p, owner):
            clauses = ["firebase_project_id=%s", "owner_uid=%s", "deleted_at IS NULL"]
            args = list(owner)
            for value, clause in (
                (start, "occurred_at>=%s"),
                (end, "occurred_at<=%s"),
                (category, "category=%s"),
            ):
                if value is not None:
                    clauses.append(clause)
                    args.append(value)
            if cursor:
                try:
                    stamp, identifier = cursor.split("|", 1)
                    stamp = datetime.fromisoformat(stamp)
                    if stamp.tzinfo is None:
                        raise ValueError()
                    identifier = UUID(identifier)
                except ValueError:
                    raise ApiError(422, "INVALID_CURSOR", "Cursor tidak valid.") from None
                clauses.append("(occurred_at,id)<(%s,%s)")
                args.extend((stamp, identifier))
            rows = c.execute(
                "SELECT * FROM ledger_transactions WHERE "
                + " AND ".join(clauses)
                + " ORDER BY occurred_at DESC,id DESC LIMIT %s",
                (*args, limit + 1),
            ).fetchall()
            items = rows[:limit]
            next_cursor = None
            if len(rows) > limit:
                next_cursor = f"{items[-1]['occurred_at'].isoformat()}|{items[-1]['id']}"
            return TransactionPage(
                items=[transaction(r) for r in items],
                next_cursor=next_cursor,
                financial_revision=p["financial_revision"],
            )

        return self.run(identity, read)
