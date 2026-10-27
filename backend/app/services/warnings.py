"""Deterministic warning persistence and retry-safe fake delivery boundary."""

from datetime import UTC, datetime, time, timedelta
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from psycopg.types.json import Jsonb
from pydantic import BaseModel, ConfigDict, Field

from app.core.errors import ApiError
from app.services.planning_domain import forecast

RULES = ("CURRENT_BELOW_SAFE", "FORECAST_BELOW_SAFE", "CASHFLOW_DETERIORATED")
DEFAULT_PREFERENCES = {"enabled_types": list(RULES), "push_opt_in": False}


class WarningPreferences(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_revision: int = Field(ge=0)
    enabled_types: list[str] = Field(default_factory=lambda: list(RULES), max_length=3)
    push_opt_in: bool = False

    def validate_types(self):
        if any(value not in RULES for value in self.enabled_types) or len(
            set(self.enabled_types)
        ) != len(self.enabled_types):
            raise ApiError(422, "INVALID_WARNING_TYPES", "Jenis warning tidak valid.")


class WarningItem(BaseModel):
    id: UUID
    rule: str
    status: str
    first_detected_at: datetime
    last_detected_at: datetime
    financial_revision: int
    details: dict
    basis: dict


class WarningPage(BaseModel):
    financial_revision: int
    generated_at: datetime
    preferences: WarningPreferences
    items: list[WarningItem]


def _now():
    return datetime.now(UTC)


def _preferences(row):
    value = row.get("warning_preferences") or DEFAULT_PREFERENCES
    return {
        "enabled_types": list(value.get("enabled_types", RULES)),
        "push_opt_in": bool(value.get("push_opt_in", False)),
    }


def _basis(projection):
    return {
        "as_of": projection.as_of.isoformat(),
        "timezone": projection.timezone,
        "rule_version": projection.rule_version,
        "horizon": projection.horizon,
        "safe_balance": projection.safe_balance,
        "starts_on": projection.starts_on.isoformat(),
        "ends_on": projection.ends_on.isoformat(),
    }


def recompute(c, profile, owner, *, now=None, deterioration=False):
    """Reconcile active episodes inside the caller's profile-locked transaction."""
    now = now or _now()
    active = {}
    if profile["opening_at"] is not None:
        from app.services.planning import all_occurrences, snapshot

        ledger = c.execute(
            "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
            "AND owner_uid=%s AND deleted_at IS NULL",
            owner,
        ).fetchall()
        _, _, _ = snapshot(c, owner)
        occurrences = all_occurrences(
            c, owner, now.astimezone(ZoneInfo(profile["timezone"])).date() + timedelta(days=30)
        )
        planning = c.execute(
            "SELECT * FROM planning_status WHERE firebase_project_id=%s AND owner_uid=%s", owner
        ).fetchall()
        projection = forecast(profile, ledger, occurrences, planning, now, "30d")
        if projection.current_below_safe:
            active["CURRENT_BELOW_SAFE"] = {
                "balance": projection.recorded_balance,
                "safe_balance": projection.safe_balance,
            }
        if projection.forecast_below_safe:
            active["FORECAST_BELOW_SAFE"] = {
                "first_below_safe": projection.first_below_safe.isoformat()
                if projection.first_below_safe
                else None,
                "minimum_balance": projection.minimum_balance,
            }
        if deterioration:
            active["CASHFLOW_DETERIORATED"] = {
                "first_below_safe": projection.first_below_safe.isoformat()
                if projection.first_below_safe
                else None
            }

    preferences = _preferences(profile)
    for rule in RULES:
        current = c.execute(
            "SELECT * FROM warning_episodes WHERE firebase_project_id=%s "
            "AND owner_uid=%s AND rule=%s AND status='active' FOR UPDATE",
            (*owner, rule),
        ).fetchone()
        detail = active.get(rule)
        if detail is not None and rule in preferences["enabled_types"]:
            basis = _basis(projection)
            if current:
                c.execute(
                    "UPDATE warning_episodes SET last_detected_at=%s, "
                    "financial_revision=%s, details=%s, basis=%s WHERE id=%s",
                    (
                        now,
                        profile["financial_revision"],
                        Jsonb(detail),
                        Jsonb(basis),
                        current["id"],
                    ),
                )
            else:
                episode_id = uuid4()
                c.execute(
                    "INSERT INTO warning_episodes (id,firebase_project_id,owner_uid,rule,"
                    "status,first_detected_at,last_detected_at,financial_revision,details,basis) "
                    "VALUES (%s,%s,%s,%s,'active',%s,%s,%s,%s,%s)",
                    (
                        episode_id,
                        *owner,
                        rule,
                        now,
                        now,
                        profile["financial_revision"],
                        Jsonb(detail),
                        Jsonb(basis),
                    ),
                )
                if preferences["push_opt_in"] and _push_window(profile["timezone"], now):
                    c.execute(
                        "INSERT INTO warning_outbox (id,episode_id,firebase_project_id,owner_uid,"
                        "status,not_before) VALUES (%s,%s,%s,%s,'pending',%s)",
                        (uuid4(), episode_id, *owner, now),
                    )
        elif current:
            c.execute(
                "UPDATE warning_episodes SET status='resolved', resolved_at=%s, "
                "last_detected_at=%s WHERE id=%s",
                (now, now, current["id"]),
            )
            c.execute(
                "UPDATE warning_outbox SET status='cancelled' WHERE episode_id=%s "
                "AND status IN ('pending','claimed')",
                (current["id"],),
            )


def _push_window(timezone, now):
    local = now.astimezone(ZoneInfo(timezone)).time()
    return local >= time(8) and local < time(21)


def list_warnings(c, profile, owner):
    rows = c.execute(
        "SELECT * FROM warning_episodes WHERE firebase_project_id=%s AND owner_uid=%s "
        "AND status='active' ORDER BY rule",
        owner,
    ).fetchall()
    return WarningPage(
        financial_revision=profile["financial_revision"],
        generated_at=_now(),
        preferences=WarningPreferences(
            expected_revision=profile["financial_revision"], **_preferences(profile)
        ),
        items=[WarningItem.model_validate(dict(row)) for row in rows],
    )
