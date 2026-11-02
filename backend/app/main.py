"""Public infrastructure health and Firebase-authenticated self profile."""

from contextlib import asynccontextmanager
from typing import Annotated, Literal

from fastapi import Depends, FastAPI, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel

from app.account_routes import account_router
from app.assistant_routes import assistant_router
from app.core.errors import ErrorResponse, install_error_handlers
from app.core.settings import Settings
from app.integrations.identity import Identity, TokenVerifier, token_verifier, unauthenticated
from app.integrations.providers import configured_providers
from app.ledger_routes import ledger_router
from app.planning_routes import planning_router
from app.services.accounts import AccountService, IdentityDeletion
from app.services.health import HealthService, health_service
from app.services.profiles import Profile, ProfileService
from app.warning_routes import warning_router


class LiveHealth(BaseModel):
    status: Literal["alive"] = "alive"


class DependencyHealth(BaseModel):
    postgres: Literal["up", "down"]
    redis: Literal["up", "down"]


class ReadyHealth(BaseModel):
    status: Literal["ready", "not_ready"]
    dependencies: DependencyHealth


def create_app(
    settings: Settings | None = None,
    health: HealthService | None = None,
    verifier: TokenVerifier | None = None,
) -> FastAPI:
    settings = settings if settings is not None else Settings()
    service = health if health is not None else health_service(settings)
    if verifier is not None and settings.app_env != "test":
        raise ValueError("Injected identity verifier is test-only")
    identity_verifier = verifier if verifier is not None else token_verifier(settings)
    profiles = ProfileService(settings)
    accounts = AccountService(settings)
    deletion = IdentityDeletion(settings)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        try:
            yield
        finally:
            identity_verifier.close()
            deletion.close()
            if hasattr(app.state.providers.push, "close"):
                app.state.providers.push.close()

    app = FastAPI(title="HEBAT API", version="0.2.0", lifespan=lifespan)
    install_error_handlers(app)
    app.state.providers = configured_providers(settings)
    bearer = HTTPBearer(auto_error=False, scheme_name="FirebaseIdToken")

    def verified_identity(
        credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
    ) -> Identity:
        if (
            credentials is None
            or not credentials.credentials
            or len(credentials.credentials) > 16384
        ):
            raise unauthenticated()
        return identity_verifier.verify(credentials.credentials)

    def current_identity(identity: Annotated[Identity, Depends(verified_identity)]) -> Identity:
        accounts.require_consent(identity)
        return identity

    @app.get(
        "/api/v1/profile",
        response_model=Profile,
        responses={
            401: {"model": ErrorResponse, "description": "Invalid or revoked Firebase ID token"},
            403: {"model": ErrorResponse, "description": "Pilot access denied"},
            503: {"model": ErrorResponse, "description": "Identity/profile service unavailable"},
        },
    )
    def profile(
        response: Response, identity: Annotated[Identity, Depends(verified_identity)]
    ) -> Profile:
        response.headers["Cache-Control"] = "no-store"
        return profiles.get(identity)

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

    app.include_router(account_router(settings, verified_identity, deletion))
    app.include_router(assistant_router(settings, current_identity, app.state.providers.llm))
    app.include_router(ledger_router(settings, current_identity))
    app.include_router(planning_router(settings, current_identity))
    app.include_router(warning_router(settings, current_identity))
    return app
