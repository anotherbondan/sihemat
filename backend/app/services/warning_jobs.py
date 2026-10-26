"""Latest-state owner jobs, shared by Celery and local synthetic checks."""

from datetime import UTC, datetime

from app.core.database import database_connection
from app.integrations.identity import Identity
from app.services.notifications import WIB, NotificationService
from app.services.warnings import reconcile_warnings


def due_owners(settings, now=None, after=None, limit=100):
    now = now or datetime.now(UTC)
    local = now.astimezone(WIB)
    with database_connection(settings) as c:
        rows = c.execute(
            "SELECT p.firebase_project_id,p.owner_uid FROM account_profiles p "
            "LEFT JOIN warning_daily_runs d USING(firebase_project_id,owner_uid) "
            "WHERE (%s::text IS NULL OR (p.firebase_project_id,p.owner_uid)>(%s,%s)) "
            "AND ((%s AND (d.evaluated_on IS NULL OR d.evaluated_on<%s)) OR EXISTS "
            "(SELECT 1 FROM push_outbox b WHERE b.firebase_project_id=p.firebase_project_id "
            "AND b.owner_uid=p.owner_uid AND b.state='pending' AND b.available_at<=%s)) "
            "ORDER BY p.firebase_project_id,p.owner_uid LIMIT %s",
            (
                after[0] if after else None,
                *(after or ("", "")),
                local.hour >= 8,
                local.date(),
                now,
                limit,
            ),
        ).fetchall()
    return rows


def run_owner(settings, project_id, uid, adapter, now=None):
    identity = Identity(project_id, uid)
    service = NotificationService(settings)
    now = now or datetime.now(UTC)
    local = now.astimezone(WIB)

    def refresh(c, p, o):
        # No bootstrap. Missing/deleted owners remain absent on delayed tasks.
        prior = c.execute(
            "SELECT evaluated_on FROM warning_daily_runs WHERE "
            "firebase_project_id=%s AND owner_uid=%s",
            o,
        ).fetchone()
        if local.hour >= 8 and (prior is None or prior["evaluated_on"] < local.date()):
            reconcile_warnings(c, p, o, now)
            c.execute(
                "INSERT INTO warning_daily_runs(firebase_project_id,owner_uid,evaluated_on) "
                "VALUES (%s,%s,%s) ON CONFLICT(firebase_project_id,owner_uid) DO UPDATE SET "
                "evaluated_on=EXCLUDED.evaluated_on",
                (*o, local.date()),
            )
        return c.execute(
            "SELECT id FROM push_outbox WHERE firebase_project_id=%s AND owner_uid=%s "
            "AND state='pending' AND available_at<=%s ORDER BY available_at,id LIMIT 100",
            (*o, now),
        ).fetchall()

    events = service.run_existing(identity, refresh) or []
    for row in events:
        service.dispatch(identity, row["id"], adapter, now)
    return len(events)
