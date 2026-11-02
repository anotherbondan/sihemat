"""Explicit, transactional SQL migrations; never invoked on application startup."""

import hashlib
from pathlib import Path

from psycopg import sql

from app.core.database import database_connection
from app.core.settings import Settings

MIGRATIONS = Path(__file__).resolve().parents[1] / "migrations"


def assert_current(connection, settings):
    expected = {
        path.name: hashlib.sha256(path.read_text(encoding="utf-8").encode()).hexdigest()
        for path in sorted(MIGRATIONS.glob("[0-9][0-9][0-9]_*.sql"))
    }
    actual = dict(
        connection.execute(
            sql.SQL("SELECT version,checksum FROM {}.schema_migrations").format(
                sql.Identifier(settings.database_schema)
            )
        ).fetchall()
    )
    if actual != expected:
        raise RuntimeError("Database schema is not current")


def migrate(settings: Settings) -> list[str]:
    applied = []
    with database_connection(settings) as connection:
        connection.execute(
            "SELECT pg_advisory_xact_lock(hashtext(%s))",
            (f"hebat:migrations:{settings.database_schema}",),
        )
        connection.execute(
            sql.SQL("CREATE SCHEMA IF NOT EXISTS {}").format(
                sql.Identifier(settings.database_schema)
            )
        )
        connection.execute("""CREATE TABLE IF NOT EXISTS schema_migrations (
            version TEXT PRIMARY KEY, checksum TEXT NOT NULL,
            applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP)""")
        existing = dict(
            connection.execute("SELECT version, checksum FROM schema_migrations").fetchall()
        )
        files = sorted(MIGRATIONS.glob("[0-9][0-9][0-9]_*.sql"))
        if set(existing) - {path.name for path in files}:
            raise RuntimeError("Database has migrations unknown to this application")
        for path in files:
            content = path.read_text(encoding="utf-8")
            checksum = hashlib.sha256(content.encode()).hexdigest()
            if path.name in existing:
                if existing[path.name] != checksum:
                    raise RuntimeError("Applied migration checksum changed")
                continue
            connection.execute(content)
            connection.execute(
                "INSERT INTO schema_migrations (version, checksum) VALUES (%s, %s)",
                (path.name, checksum),
            )
            applied.append(path.name)
    return applied


if __name__ == "__main__":
    try:
        result = migrate(Settings())
    except Exception:
        raise SystemExit(
            "Migration failed; inspect configuration/schema privately, no data reset."
        ) from None
    print("Applied: " + (", ".join(result) if result else "none (already current)"))
