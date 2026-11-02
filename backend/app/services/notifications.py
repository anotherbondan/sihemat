"""Opt-in state and durable at-most-once push attempts; fake transport by default."""

import hashlib
import json
from datetime import UTC, datetime, time, timedelta
from typing import Literal
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from psycopg.types.json import Jsonb
from pydantic import BaseModel, ConfigDict, Field, SecretStr, model_validator

from app.core.errors import ApiError
from app.services.ledger import LedgerService

Rule = Literal["CURRENT_BELOW_SAFE", "FORECAST_BELOW_SAFE", "CASHFLOW_DETERIORATED"]
RULES = ["CURRENT_BELOW_SAFE", "FORECAST_BELOW_SAFE", "CASHFLOW_DETERIORATED"]
WIB = ZoneInfo("Asia/Jakarta")


class PreferencesInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_preferences_revision: int = Field(ge=0, strict=True)
    push_enabled: bool = Field(strict=True)
    enabled_types: list[Rule] = Field(max_length=3)

    @model_validator(mode="after")
    def unique(self):
        if len(set(self.enabled_types)) != len(self.enabled_types):
            raise ValueError("Duplicate warning types")
        return self


class Preferences(BaseModel):
    financial_revision: int
    preferences_revision: int
    confirmed: bool
    push_enabled: bool
    enabled_types: list[Rule]


class DeviceInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_device_revision: int = Field(ge=0, strict=True)
    permission: Literal["unknown", "denied", "revoked", "permitted"]
    token: SecretStr | None = Field(default=None, min_length=1, max_length=4096)

    @model_validator(mode="after")
    def permitted_token(self):
        if self.permission != "permitted" and self.token is not None:
            raise ValueError("Only a permitted device may supply a token")
        return self


class Device(BaseModel):
    financial_revision: int
    id: UUID
    device_revision: int
    permission: Literal["unknown", "denied", "revoked", "permitted"]


def preferences(c, p, o):
    row = c.execute(
        "SELECT * FROM warning_preferences WHERE firebase_project_id=%s AND owner_uid=%s", o
    ).fetchone()
    return Preferences(
        financial_revision=p["financial_revision"],
        preferences_revision=row["revision"] if row else 0,
        confirmed=row is not None,
        push_enabled=row["push_enabled"] if row else False,
        enabled_types=row["enabled_types"] if row else RULES,
    )


def device(c, p, o, did):
    row = c.execute(
        "SELECT id,revision,permission FROM push_devices WHERE firebase_project_id=%s "
        "AND owner_uid=%s AND id=%s",
        (*o, did),
    ).fetchone()
    if row is None:
        raise ApiError(404, "NOT_FOUND", "Perangkat tidak ditemukan.")
    return Device(
        financial_revision=p["financial_revision"],
        id=row["id"],
        device_revision=row["revision"],
        permission=row["permission"],
    )


def next_daytime(now):
    local = now.astimezone(WIB)
    if local.hour < 8:
        return datetime.combine(local.date(), time(8), WIB).astimezone(UTC)
    if local.hour >= 21:
        return datetime.combine(local.date() + timedelta(days=1), time(8), WIB).astimezone(UTC)
    return now


def eligible_device(c, o, rule):
    row = c.execute(
        "SELECT 1 FROM warning_preferences WHERE firebase_project_id=%s AND owner_uid=%s "
        "AND push_enabled AND %s=ANY(enabled_types)",
        (*o, rule),
    ).fetchone()
    if not row:
        return None
    return c.execute(
        "SELECT id,token FROM push_devices WHERE firebase_project_id=%s AND owner_uid=%s "
        "AND permission='permitted' AND token IS NOT NULL ORDER BY updated_at DESC,id LIMIT 1",
        o,
    ).fetchone()


def enqueue_new(c, p, o, wid, rule, now):
    if eligible_device(c, o, rule):
        c.execute(
            "INSERT INTO push_outbox(id,warning_id,firebase_project_id,owner_uid,rule,"
            "financial_revision,state,available_at) VALUES (%s,%s,%s,%s,%s,%s,%s,%s) "
            "ON CONFLICT(warning_id) DO NOTHING",
            (uuid4(), wid, *o, rule, p["financial_revision"], "pending", next_daytime(now)),
        )


class NotificationService(LedgerService):
    def get_preferences(self, identity):
        return self.run(identity, preferences)

    @staticmethod
    def receipt(c, o, key, operation, payload):
        digest = hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()
        prior = c.execute(
            "SELECT operation,body_hash FROM financial_receipts "
            "WHERE firebase_project_id=%s AND owner_uid=%s AND operation_key=%s",
            (*o, key),
        ).fetchone()
        if prior and (prior["operation"] != operation or prior["body_hash"] != digest):
            raise ApiError(409, "KEY_CONFLICT", "Kunci operasi telah digunakan.")
        return prior is not None, digest

    @staticmethod
    def remember(c, o, key, operation, digest):
        c.execute(
            "INSERT INTO financial_receipts(firebase_project_id,owner_uid,operation_key,"
            "operation,body_hash,result) VALUES (%s,%s,%s,%s,%s,%s)",
            (*o, key, operation, digest, Jsonb({})),
        )

    def set_preferences(self, identity, key, body):
        def apply(c, p, o):
            prior, digest = self.receipt(c, o, key, "warning-preferences", body.model_dump())
            current = preferences(c, p, o)
            if prior:
                return current  # retry never reinstates an old opt-in
            if body.expected_preferences_revision != current.preferences_revision:
                raise ApiError(409, "REVISION_STALE", "Preferensi berubah. Muat ulang.")
            c.execute(
                "INSERT INTO warning_preferences(firebase_project_id,owner_uid,revision,"
                "push_enabled,enabled_types) VALUES (%s,%s,%s,%s,%s) "
                "ON CONFLICT(firebase_project_id,owner_uid) DO UPDATE SET "
                "revision=EXCLUDED.revision,push_enabled=EXCLUDED.push_enabled,"
                "enabled_types=EXCLUDED.enabled_types",
                (*o, current.preferences_revision + 1, body.push_enabled, body.enabled_types),
            )
            self.remember(c, o, key, "warning-preferences", digest)
            self.cancel_ineligible(c, o)
            return preferences(c, p, o)

        return self.run(identity, apply)

    def set_device(self, identity, did, key, body):
        def apply(c, p, o):
            payload = body.model_dump(exclude={"token"})
            token = body.token.get_secret_value() if body.token else None
            token_hash = hashlib.sha256(token.encode()).hexdigest() if token else None
            payload["token_hash"] = token_hash
            operation = "push-device:" + str(did)
            prior, digest = self.receipt(c, o, key, operation, payload)
            if prior:
                return device(c, p, o, did)
            old = c.execute(
                "SELECT revision FROM push_devices WHERE firebase_project_id=%s "
                "AND owner_uid=%s AND id=%s",
                (*o, did),
            ).fetchone()
            revision = old["revision"] if old else 0
            if revision != body.expected_device_revision:
                raise ApiError(409, "REVISION_STALE", "Status perangkat berubah. Muat ulang.")
            if token_hash:
                # Global token uniqueness prevents the same endpoint receiving another owner's data.
                # Serialize token registration across owners without exposing their identities.
                c.execute("SELECT pg_advisory_xact_lock(hashtext(%s))", ("push:" + token_hash,))
                used = c.execute(
                    "SELECT 1 FROM push_devices WHERE token_hash=%s AND "
                    "NOT (firebase_project_id=%s AND owner_uid=%s AND id=%s)",
                    (token_hash, *o, did),
                ).fetchone()
                if used:
                    raise ApiError(409, "DEVICE_IN_USE", "Lepaskan sesi perangkat sebelumnya.")
            c.execute(
                "INSERT INTO push_devices(firebase_project_id,owner_uid,id,revision,permission,"
                "token,token_hash,updated_at) VALUES (%s,%s,%s,%s,%s,%s,%s,%s) "
                "ON CONFLICT(firebase_project_id,owner_uid,id) DO UPDATE SET "
                "revision=EXCLUDED.revision,permission=EXCLUDED.permission,token=EXCLUDED.token,"
                "token_hash=EXCLUDED.token_hash,updated_at=EXCLUDED.updated_at",
                (*o, did, revision + 1, body.permission, token, token_hash, datetime.now(UTC)),
            )
            self.remember(c, o, key, operation, digest)
            self.cancel_ineligible(c, o)
            return device(c, p, o, did)

        return self.run(identity, apply)

    @staticmethod
    def cancel_ineligible(c, o):
        rows = c.execute(
            "SELECT id,rule FROM push_outbox WHERE firebase_project_id=%s "
            "AND owner_uid=%s AND state='pending'",
            o,
        ).fetchall()
        for row in rows:
            if not eligible_device(c, o, row["rule"]):
                c.execute(
                    "UPDATE push_outbox SET state='cancelled' WHERE id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s",
                    (row["id"], *o),
                )

    def dispatch(self, identity, event_id, adapter, now=None):
        """Commit reservation before provider work; never auto-resend a claimed event."""
        fixed_time = now is not None
        from app.services.warnings import reconcile_warnings

        now = now or datetime.now(UTC)

        def claim(c, p, o):
            # Never bootstrap a deleted owner from a delayed job: caller must use run_existing.
            reconcile_warnings(c, p, o, now)
            row = c.execute(
                "SELECT * FROM push_outbox WHERE id=%s AND firebase_project_id=%s "
                "AND owner_uid=%s AND state='pending'",
                (event_id, *o),
            ).fetchone()
            if row is None:
                return False
            warning = c.execute(
                "SELECT * FROM warning_episodes WHERE id=%s "
                "AND firebase_project_id=%s AND owner_uid=%s",
                (row["warning_id"], *o),
            ).fetchone()
            if (
                warning["resolved_at"] is not None
                or warning["evaluation_status"] != "complete"
                or not eligible_device(c, o, row["rule"])
            ):
                c.execute(
                    "UPDATE push_outbox SET state='cancelled' WHERE id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s",
                    (event_id, *o),
                )
                return False
            last = c.execute(
                "SELECT max(attempted_at) AS at FROM push_outbox WHERE "
                "firebase_project_id=%s AND owner_uid=%s AND rule=%s",
                (*o, row["rule"]),
            ).fetchone()["at"]
            available = next_daytime(max(now, last + timedelta(hours=24)) if last else now)
            if row["available_at"] > now or available > now:
                c.execute(
                    "UPDATE push_outbox SET available_at=%s WHERE id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s",
                    (max(row["available_at"], available), event_id, *o),
                )
                return False
            c.execute(
                "UPDATE push_outbox SET state='claimed',attempted_at=%s,financial_revision=%s "
                "WHERE id=%s AND firebase_project_id=%s AND owner_uid=%s",
                (now, p["financial_revision"], event_id, *o),
            )
            return True

        if not self.run_existing(identity, claim):
            return "skipped"

        try:
            if hasattr(adapter, "prepare"):
                adapter.prepare()  # OAuth refresh must not hold the financial owner lock.
        except Exception:

            def unavailable(c, p, o):
                c.execute(
                    "UPDATE push_outbox SET state='uncertain',completed_at=%s WHERE id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s AND state='claimed'",
                    (now, event_id, *o),
                )

            self.run_existing(identity, unavailable)
            return "uncertain"

        if not fixed_time:
            now = datetime.now(UTC)

        def send(c, p, o):
            # Hold owner lock over the bounded provider call so server-side revocation
            # cannot commit between this last eligibility check and dispatch.
            reconcile_warnings(c, p, o, now)
            row = c.execute(
                "SELECT b.*,w.resolved_at,w.evaluation_status FROM push_outbox b "
                "JOIN warning_episodes w ON w.id=b.warning_id WHERE b.id=%s "
                "AND b.firebase_project_id=%s AND b.owner_uid=%s AND b.state='claimed'",
                (event_id, *o),
            ).fetchone()
            target = eligible_device(c, o, row["rule"]) if row else None
            state = "cancelled"
            if (
                row
                and row["resolved_at"] is None
                and row["evaluation_status"] == "complete"
                and target
                and next_daytime(now) == now
            ):
                try:
                    receipt = adapter.send(target["token"], str(event_id))
                    state = (
                        "simulated"
                        if receipt.simulated
                        else "sent"
                        if receipt.delivered
                        else "uncertain"
                    )
                except Exception:
                    state = "uncertain"  # no raw provider/token data in logs or persistence
            c.execute(
                "UPDATE push_outbox SET state=%s,completed_at=%s WHERE id=%s "
                "AND firebase_project_id=%s AND owner_uid=%s",
                (state, now, event_id, *o),
            )
            return state

        return self.run_existing(identity, send) or "skipped"
