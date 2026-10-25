import socket

import pytest
from fastapi.testclient import TestClient

from app.core.settings import Settings
from app.main import create_app

pytestmark = pytest.mark.integration


def test_real_postgres_redis_readiness():
    # Uses the configured local DB/Redis. Probe does SELECT 1/PING only.
    with TestClient(create_app(Settings())) as client:
        response = client.get("/api/v1/health/ready")
    assert response.status_code == 200, response.json()
    assert response.json()["dependencies"] == {"postgres": "up", "redis": "up"}


@pytest.mark.parametrize("dependency", ["postgres", "redis"])
def test_real_driver_refuses_unavailable_dependency(dependency):
    # Bind but do not listen: reserve a local port with no accepting service.
    with socket.socket() as closed_port:
        closed_port.bind(("127.0.0.1", 0))
        settings = Settings()
        changes = {f"{dependency}_port": closed_port.getsockname()[1]}
        if dependency == "postgres":
            changes.update(database_url=None, postgres_host="127.0.0.1")
        else:
            changes.update(redis_url=None, redis_host="127.0.0.1")
        with TestClient(create_app(settings.model_copy(update=changes))) as client:
            assert client.get("/api/v1/health/live").status_code == 200
            response = client.get("/api/v1/health/ready")
    assert response.status_code == 503
    assert response.json()["dependencies"][dependency] == "down"
    other = "redis" if dependency == "postgres" else "postgres"
    assert response.json()["dependencies"][other] == "up"
