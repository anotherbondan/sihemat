from typing import Annotated

from fastapi import APIRouter, Depends, Response

from app.core.errors import ErrorResponse
from app.integrations.identity import Identity
from app.services.warnings import WarningPage, WarningService


def warning_router(settings, current_identity):
    service = WarningService(settings)
    router = APIRouter(prefix="/api/v1")

    @router.get(
        "/warnings",
        response_model=WarningPage,
        responses={s: {"model": ErrorResponse} for s in (401, 403, 503)},
    )
    def warnings(response: Response, identity: Annotated[Identity, Depends(current_identity)]):
        response.headers["Cache-Control"] = "no-store"
        return service.refresh(identity)

    return router
