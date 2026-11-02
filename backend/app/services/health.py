"""Bounded, read-only infrastructure probes; no schema or financial writes."""

from collections.abc import Callable
from dataclasses import dataclass

import psycopg
from redis import Redis
from redis.backoff import NoBackoff
from redis.retry import Retry

from app.core.settings import Settings


def check_postgres(settings: Settings) -> None:
    options = {"connect_timeout": 2, "options": "-c statement_timeout=2000"}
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
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            if cursor.fetchone() != (1,):
                raise RuntimeError("Database probe failed")
            if settings.app_env == "participant":
                from app.migrate import assert_current

                assert_current(connection, settings)


def check_redis(settings: Settings) -> None:
    options = {
        "socket_connect_timeout": 2,
        "socket_timeout": 2,
        "retry": Retry(NoBackoff(), 0),
    }
    if settings.redis_url:
        client = Redis.from_url(settings.redis_url.get_secret_value(), **options)
    else:
        client = Redis(host=settings.redis_host, port=settings.redis_port, **options)
    with client:
        if client.ping() is not True:
            raise RuntimeError("Redis probe failed")


@dataclass(frozen=True)
class HealthService:
    postgres_probe: Callable[[], None]
    redis_probe: Callable[[], None]

    def dependencies(self) -> dict[str, str]:
        result = {}
        for name, probe in (("postgres", self.postgres_probe), ("redis", self.redis_probe)):
            try:
                probe()
                result[name] = "up"
            except Exception:
                # Never return/log raw driver exceptions: they may contain credentials.
                result[name] = "down"
        return result


def health_service(settings: Settings) -> HealthService:
    return HealthService(lambda: check_postgres(settings), lambda: check_redis(settings))
