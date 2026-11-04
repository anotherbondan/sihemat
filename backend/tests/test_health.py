import json

import pytest
from fastapi.testclient import TestClient

from app.core.settings import ROOT, Settings
from app.main import create_app
from app.services.health import HealthService


def configuration(**overrides):
    return Settings(_env_file=None, app_env="test", **overrides)


def up():
    pass


def down():
    raise RuntimeError("password=DO_NOT_LEAK / private endpoint")


def test_liveness_never_probes_dependencies():
    def forbidden():
        pytest.fail("Liveness must not contact a dependency")

    with TestClient(create_app(configuration(), HealthService(forbidden, forbidden))) as client:
        response = client.get("/api/v1/health/live")
    assert response.status_code == 200
    assert response.json() == {"status": "alive"}
    assert response.headers["cache-control"] == "no-store"
    fixtures = json.loads((ROOT / "contracts/examples/health-v0.1.json").read_text())
    assert response.json() == fixtures["live"]


@pytest.mark.parametrize(
    "postgres_up,redis_up", [(True, True), (False, True), (True, False), (False, False)]
)
def test_readiness_reports_each_dependency_without_secrets(postgres_up, redis_up):
    service = HealthService(up if postgres_up else down, up if redis_up else down)
    with TestClient(create_app(configuration(), service)) as client:
        response = client.get("/api/v1/health/ready")
    ready = postgres_up and redis_up
    assert response.status_code == (200 if ready else 503)
    assert response.json() == {
        "status": "ready" if ready else "not_ready",
        "dependencies": {
            "postgres": "up" if postgres_up else "down",
            "redis": "up" if redis_up else "down",
        },
    }
    assert "DO_NOT_LEAK" not in response.text
    fixtures = json.loads((ROOT / "contracts/examples/health-v0.1.json").read_text())
    assert {"status": response.status_code, "body": response.json()} in fixtures["readiness"]
    assert response.headers["cache-control"] == "no-store"


def test_recovery_is_checked_again_not_cached():
    attempts = 0

    def recovering():
        nonlocal attempts
        attempts += 1
        if attempts == 1:
            down()

    with TestClient(create_app(configuration(), HealthService(recovering, up))) as client:
        assert client.get("/api/v1/health/ready").status_code == 503
        assert client.get("/api/v1/health/ready").status_code == 200


def test_runtime_routes_are_authenticated():
    with TestClient(create_app(configuration(), HealthService(up, up))) as client:
        schema = client.get("/openapi.json").json()
        assert set(schema["paths"]) == {
            "/api/v1/health/live",
            "/api/v1/health/ready",
            "/api/v1/profile",
            "/api/v1/consent",
            "/api/v1/account",
            "/api/v1/session/logout",
            "/api/v1/warnings",
            "/api/v1/warning-preferences",
            "/api/v1/push-devices/{did}",
            "/api/v1/conversations",
            "/api/v1/conversations/{cid}",
            "/api/v1/conversations/{cid}/messages",
            "/api/v1/transaction-drafts",
            "/api/v1/transaction-drafts/{did}",
            "/api/v1/transaction-drafts/{did}/confirm",
            "/api/v1/transactions/{item_id}/details",
            "/api/v1/onboarding",
            "/api/v1/dashboard",
            "/api/v1/transaction-report",
            "/api/v1/transactions",
            "/api/v1/transactions/{item_id}",
            "/api/v1/schedules",
            "/api/v1/schedules/{sid}",
            "/api/v1/occurrences",
            "/api/v1/planning-status",
            "/api/v1/projections",
            "/api/v1/simulations",
            "/api/v1/transactions/{item_id}/allocations",
            "/api/v1/schedules/{sid}/occurrences/{on}",
        }
        assert "503" in schema["paths"]["/api/v1/health/ready"]["get"]["responses"]
        assert client.get("/api/v1/profile").status_code == 401
        assert client.get("/api/v1/transaction-report").status_code == 401
        assert client.post("/api/v1/session/logout", json={}).status_code == 401
        response = client.get("/api/v1/profile", headers={"Authorization": "Bearer synthetic"})
        assert response.status_code == 503
        assert response.json()["error"]["code"] == "AUTH_UNAVAILABLE"
        assert client.post("/api/v1/transactions", json={}).status_code == 401
