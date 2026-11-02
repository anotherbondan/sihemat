"""Operator tools default to dry run. Never print account identities or raw data."""

import argparse
import json
from datetime import UTC, datetime, timedelta

from app.core.database import database_connection
from app.core.settings import Settings
from app.integrations.durable_budget import DurableBudget, owner_hash
from app.services.accounts import account_lock, purge_owner, retry_identity_deletions


def reapply_deletions(settings, apply=False):
    """Reapply minimal tombstones after restoring a backup, before opening traffic."""
    count = 0
    with database_connection(settings) as c:
        owners = c.execute("SELECT firebase_project_id,owner_uid FROM account_profiles").fetchall()
        deleted = {
            row[0] for row in c.execute("SELECT owner_hash FROM account_deletions").fetchall()
        }
        for owner in owners:
            if owner_hash(*owner) not in deleted:
                continue
            count += 1
            if apply:
                account_lock(c, owner)
                c.execute(
                    "SELECT owner_uid FROM account_profiles WHERE "
                    "firebase_project_id=%s AND owner_uid=%s FOR UPDATE",
                    owner,
                )
                purge_owner(c, owner)
    return {"mode": "apply" if apply else "dry_run", "accounts": count}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "command",
        choices=["reapply-deletions", "retry-identity-deletions", "budget", "declare-completion"],
    )
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--completed-at", type=datetime.fromisoformat)
    args = parser.parse_args()
    try:
        settings = Settings()
        if args.command == "declare-completion":
            completed = args.completed_at
            if (
                not completed
                or completed.tzinfo is None
                or completed > datetime.now(UTC)
                or not settings.firebase_project_id
            ):
                raise ValueError("Explicit project and past timezone-aware completion required")
            due = completed + timedelta(days=29)
            if args.apply:
                with database_connection(settings) as c:
                    c.execute(
                        "INSERT INTO "
                        "study_lifecycle(firebase_project_id,research_completed_at,purge_after)"
                        " VALUES (%s,%s,%s) ON CONFLICT DO NOTHING",
                        (settings.firebase_project_id, completed, due),
                    )
                    actual = c.execute(
                        "SELECT research_completed_at FROM study_lifecycle "
                        "WHERE firebase_project_id=%s",
                        (settings.firebase_project_id,),
                    ).fetchone()[0]
                    if actual != completed:
                        raise ValueError(
                            "Completion already declared; do not silently extend retention"
                        )
            result = {
                "mode": "apply" if args.apply else "dry_run",
                "purge_after": due.isoformat(),
                "backups": "Operator must expire managed backups by completion + 30 days",
            }
        elif args.command == "reapply-deletions":
            result = reapply_deletions(settings, args.apply)
        elif args.command == "budget":
            result = DurableBudget(settings).snapshot()
        elif args.apply:
            retry_identity_deletions(settings)
            result = {"identity_cleanup": "attempted"}
        else:
            with database_connection(settings) as c:
                count = c.execute(
                    "SELECT count(*) FROM account_deletions WHERE identity_uid IS NOT NULL"
                ).fetchone()[0]
            result = {"mode": "dry_run", "pending_identities": count}
        print(json.dumps(result))
    except Exception:
        raise SystemExit(
            "Maintenance failed; inspect configuration privately. No raw data logged."
        ) from None


if __name__ == "__main__":
    main()
