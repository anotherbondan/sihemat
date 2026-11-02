"""Identity-only routes stay accessible before consent and during deletion retry."""

from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response
from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.errors import ApiError, ErrorResponse
from app.integrations.identity import Identity
from app.services.accounts import AccountService


class ConsentInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    version: str = Field(min_length=1, max_length=120)
    accepted: bool = Field(strict=True, json_schema_extra={"const": True})

    @field_validator("accepted")
    @classmethod
    def explicit_confirmation(cls, value):
        if value is not True:
            raise ValueError("Explicit acceptance required")
        return value


class ConsentView(BaseModel):
    version: str
    notice: str
    contact: str
    research_material_retention: str
    operational_retention: str
    required: bool
    accepted: bool
    llm_adapter: str
    push_adapter: str


class DeletionView(BaseModel):
    deleted: bool
    identity_cleanup_pending: bool


class LogoutInput(BaseModel):
    model_config = ConfigDict(extra="forbid")


class LogoutView(BaseModel):
    revoked: bool


def account_router(settings, verified_identity, deletion):
    service = AccountService(settings)
    owner = Annotated[Identity, Depends(verified_identity)]

    def no_store(response: Response):
        response.headers["Cache-Control"] = "no-store"

    router = APIRouter(
        prefix="/api/v1",
        dependencies=[Depends(no_store)],
        responses={status: {"model": ErrorResponse} for status in (401, 403, 409, 410, 422, 503)},
    )

    @router.get("/consent", response_model=ConsentView)
    def consent(identity: owner):
        return service.notice(identity)

    @router.post("/consent", response_model=ConsentView)
    def accept(body: ConsentInput, identity: owner):
        return service.accept(identity, body.version)

    @router.delete("/account", response_model=DeletionView)
    def delete(identity: owner, confirm: Annotated[bool, Query()] = False):
        if not confirm:
            raise ApiError(422, "CONFIRM_REQUIRED", "Konfirmasi penghapusan akun diperlukan.")
        return service.delete(identity, deletion)

    @router.post("/session/logout", response_model=LogoutView)
    def logout(body: LogoutInput, identity: owner):
        return service.logout(identity)

    return router
