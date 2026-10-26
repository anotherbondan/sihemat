import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.core.database import database_connection
from app.integrations.identity import Identity, unauthenticated
from app.main import create_app
from app.migrate import migrate

pytestmark = pytest.mark.integration


class TestTokens:
    __test__ = False

    def verify(self, token):
        if token not in {"synthetic-a", "synthetic-b"}:
            raise unauthenticated()
        return Identity("demo-hebat", token)

    def close(self):
        pass


def test_self_profile_is_owned_by_verified_identity_not_headers_query_or_body(account_database):
    app = create_app(account_database, verifier=TestTokens())
    with TestClient(app) as client:
        for owner in ("synthetic-a", "synthetic-b"):
            assert (
                client.get(
                    "/api/v1/profile", headers={"Authorization": f"Bearer {owner}"}
                ).status_code
                == 200
            )
        with database_connection(account_database) as connection:
            connection.execute(
                """UPDATE account_profiles SET timezone='UTC'
                WHERE firebase_project_id=%s AND owner_uid=%s""",
                ("demo-hebat", "synthetic-b"),
            )
        response = client.request(
            "GET",
            "/api/v1/profile?user_id=synthetic-b",
            json={"user_id": "synthetic-b"},
            headers={"Authorization": "Bearer synthetic-a", "X-User-ID": "synthetic-b"},
        )
        assert response.status_code == 200
        fixture = Path(__file__).resolve().parents[2] / "contracts/examples/profile-v0.1.json"
        assert response.json() == json.loads(fixture.read_text())["profile"]
        assert response.headers["cache-control"] == "no-store"
        assert (
            client.get("/api/v1/profile", headers={"Authorization": "Bearer synthetic-b"}).json()[
                "timezone"
            ]
            == "UTC"
        )
        assert (
            client.get(
                "/api/v1/profiles/synthetic-b", headers={"Authorization": "Bearer synthetic-a"}
            ).status_code
            == 404
        )
        assert (
            client.patch(
                "/api/v1/profile",
                json={"user_id": "synthetic-b"},
                headers={"Authorization": "Bearer synthetic-a"},
            ).status_code
            == 405
        )


def test_concurrent_profile_bootstrap_is_unique(account_database):
    def request(_):
        with TestClient(create_app(account_database, verifier=TestTokens())) as client:
            return client.get("/api/v1/profile", headers={"Authorization": "Bearer synthetic-a"})

    with ThreadPoolExecutor(max_workers=4) as executor:
        responses = list(executor.map(request, range(8)))
    assert all(response.status_code == 200 for response in responses)
    with database_connection(account_database) as connection:
        assert connection.execute("SELECT count(*) FROM account_profiles").fetchone() == (1,)


def test_invalid_tokens_never_bootstrap_profile(account_database, caplog):
    with TestClient(create_app(account_database, verifier=TestTokens())) as client:
        for headers in (
            {},
            {"Authorization": "Basic private-secret"},
            {"Authorization": "Bearer private-secret"},
        ):
            response = client.get("/api/v1/profile", headers=headers)
            assert response.status_code == 401
            assert response.json()["error"]["code"] == "UNAUTHENTICATED"
            assert response.headers["www-authenticate"] == "Bearer"
            assert "private-secret" not in response.text
    assert "private-secret" not in caplog.text
    with database_connection(account_database) as connection:
        assert connection.execute("SELECT count(*) FROM account_profiles").fetchone() == (0,)


def test_same_uid_different_project_cannot_read_other_profile(account_database):
    from app.services.profiles import ProfileService

    profiles = ProfileService(account_database)
    profiles.get(Identity("project-a", "same-uid"))
    with database_connection(account_database) as connection:
        connection.execute(
            "UPDATE account_profiles SET timezone='UTC' WHERE firebase_project_id='project-a'"
        )
    assert profiles.get(Identity("project-b", "same-uid")).timezone == "Asia/Jakarta"


def test_migrations_are_repeatable_and_detect_checksum_drift(account_database):
    assert migrate(account_database) == []
    with database_connection(account_database) as connection:
        connection.execute("UPDATE schema_migrations SET checksum='synthetic-drift'")
    with pytest.raises(RuntimeError, match="checksum"):
        migrate(account_database)


def test_failed_migration_rolls_back_ddl_and_version_record(
    account_database, tmp_path, monkeypatch
):
    from app import migrate as runner

    versions = []
    for source in sorted(runner.MIGRATIONS.glob("*.sql")):
        (tmp_path / source.name).write_text(source.read_text(), encoding="utf-8")
        versions.append((source.name,))
    (tmp_path / "900_probe.sql").write_text(
        "CREATE TABLE migration_probe(value TEXT)", encoding="utf-8"
    )
    (tmp_path / "901_invalid.sql").write_text("THIS IS NOT SQL", encoding="utf-8")
    monkeypatch.setattr(runner, "MIGRATIONS", tmp_path)
    import psycopg

    with pytest.raises(psycopg.Error):
        runner.migrate(account_database)
    with database_connection(account_database) as connection:
        assert connection.execute("SELECT to_regclass('migration_probe')").fetchone() == (None,)
        assert (
            connection.execute("SELECT version FROM schema_migrations ORDER BY version").fetchall()
            == versions
        )


def test_missing_profile_schema_returns_generic_retryable_error(account_database):
    with database_connection(account_database) as connection:
        connection.execute("DROP TABLE account_profiles CASCADE")
    with TestClient(create_app(account_database, verifier=TestTokens())) as client:
        response = client.get("/api/v1/profile", headers={"Authorization": "Bearer synthetic-a"})
    assert response.status_code == 503
    assert response.json()["error"]["code"] == "PROFILE_UNAVAILABLE"
    assert response.json()["error"]["details"] == {}
    assert response.headers["cache-control"] == "no-store"
    assert "account_profiles" not in response.text
    assert "synthetic-a" not in response.text
