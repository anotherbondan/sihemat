"""Shared image entrypoint; exec replaces the process so shutdown signals propagate."""

import os
import sys

from app.core.database import database_connection
from app.core.settings import Settings
from app.integrations.firebase_credentials import check_runtime_credentials
from app.migrate import assert_current


def main():
    try:
        settings = Settings()
        check_runtime_credentials(settings)
        if sys.argv[1:] == ["check"]:
            with database_connection(settings) as connection:
                assert_current(connection, settings)
            print("PASS: configuration and schema current")
            return
        role = os.environ.get("SERVICE_ROLE", "api")
        if role == "api":
            port = int(os.environ.get("PORT", "8000"))
            if not 1 <= port <= 65535:
                raise ValueError("Invalid port")
            args = [
                "uvicorn",
                "app.main:create_app",
                "--factory",
                "--host",
                "0.0.0.0",
                "--port",
                str(port),
                "--no-access-log",
            ]
        elif role == "worker":
            args = [
                "celery",
                "-A",
                "app.worker:app",
                "worker",
                "--concurrency=1",
                "--loglevel=WARNING",
            ]
        elif role == "beat":
            args = [
                "celery",
                "-A",
                "app.worker:app",
                "beat",
                "--loglevel=WARNING",
                "--schedule=/tmp/hebat-beat",
            ]
        else:
            raise ValueError("Unknown service role")
    except Exception:
        raise SystemExit(
            "Startup refused: inspect runtime configuration/schema privately."
        ) from None
    os.execv(sys.executable, [sys.executable, "-m", *args])


if __name__ == "__main__":
    main()
