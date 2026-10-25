"""One synchronous PostgreSQL connection/transaction per use case."""

from contextlib import contextmanager

import psycopg
from psycopg import sql

from app.core.settings import Settings


@contextmanager
def database_connection(settings: Settings):
    options = {"connect_timeout": 2, "options": "-c statement_timeout=5000"}
    if settings.database_url:
        connection = psycopg.connect(settings.database_url.get_secret_value(), **options)
    else:
        password = settings.postgres_password.get_secret_value()
        if not password:
            raise RuntimeError("Database credential is not configured")
        connection = psycopg.connect(
            host=settings.postgres_host,
            port=settings.postgres_port,
            dbname=settings.postgres_db,
            user=settings.postgres_user,
            password=password,
            **options,
        )
    with connection:
        connection.execute(
            sql.SQL("SET search_path TO {}, pg_catalog").format(
                sql.Identifier(settings.database_schema)
            )
        )
        yield connection
