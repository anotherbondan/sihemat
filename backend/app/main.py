"""M0 public health-only API. Domain/auth routes are intentionally absent."""

from typing import Literal

from fastapi import FastAPI, Response
from pydantic import BaseModel

from app.core.settings import Settings
from app.integrations.providers import fake_providers
from app.services.health import HealthService, health_service


class LiveHealth(BaseModel):
    status: Literal["alive"] = "alive"


class DependencyHealth(BaseModel):
    postgres: Literal["up", "down"]
    redis: Literal["up", "down"]


class ReadyHealth(BaseModel):
    status: Literal["ready", "not_ready"]
    dependencies: DependencyHealth


def create_app(settings: Settings | None = None, health: HealthService | None = None) -> FastAPI:
    settings = settings if settings is not None else Settings()
    service = health if health is not None else health_service(settings)
    app = FastAPI(title="HEBAT baseline", version="0.1.0")
    app.state.providers = fake_providers()

    @app.get("/api/v1/health/live", response_model=LiveHealth)
    def live(response: Response) -> LiveHealth:
        response.headers["Cache-Control"] = "no-store"
        return LiveHealth()

    @app.get(
        "/api/v1/health/ready",
        response_model=ReadyHealth,
        responses={503: {"model": ReadyHealth, "description": "Dependency unavailable"}},
    )
    def ready(response: Response) -> ReadyHealth:
        dependencies = service.dependencies()
        available = all(value == "up" for value in dependencies.values())
        response.status_code = 200 if available else 503
        response.headers["Cache-Control"] = "no-store"
        return ReadyHealth(
            status="ready" if available else "not_ready",
            dependencies=DependencyHealth(**dependencies),
        )

    return app
