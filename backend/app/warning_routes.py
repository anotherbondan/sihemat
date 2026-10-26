from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Response

from app.core.errors import ErrorResponse
from app.integrations.identity import Identity
from app.services.notifications import (
    Device,
    DeviceInput,
    NotificationService,
    Preferences,
    PreferencesInput,
)
from app.services.notifications import device as device_view
from app.services.warnings import WarningPage, WarningService


def warning_router(settings, current_identity):
    service = WarningService(settings)
    notifications = NotificationService(settings)
    owner = Annotated[Identity, Depends(current_identity)]
    key = Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=1, max_length=128, pattern=r"^[A-Za-z0-9_-]+$"),
    ]

    def no_store(response: Response):
        response.headers["Cache-Control"] = "no-store"

    router = APIRouter(
        prefix="/api/v1",
        dependencies=[Depends(no_store)],
        responses={s: {"model": ErrorResponse} for s in (401, 403, 404, 409, 422, 503)},
    )

    @router.get(
        "/warnings",
        response_model=WarningPage,
        responses={s: {"model": ErrorResponse} for s in (401, 403, 503)},
    )
    def warnings(response: Response, identity: Annotated[Identity, Depends(current_identity)]):
        response.headers["Cache-Control"] = "no-store"
        return service.refresh(identity)

    @router.get("/warning-preferences", response_model=Preferences)
    def get_preferences(identity: owner):
        return notifications.get_preferences(identity)

    @router.patch("/warning-preferences", response_model=Preferences)
    def set_preferences(body: PreferencesInput, identity: owner, operation_key: key):
        return notifications.set_preferences(identity, operation_key, body)

    @router.get("/push-devices/{did}", response_model=Device)
    def get_device(did: UUID, identity: owner):
        return notifications.run(identity, lambda c, p, o: device_view(c, p, o, did))

    @router.put("/push-devices/{did}", response_model=Device)
    def set_device(did: UUID, body: DeviceInput, identity: owner, operation_key: key):
        return notifications.set_device(identity, did, operation_key, body)

    @router.delete("/push-devices/{did}", response_model=Device)
    def revoke_device(
        did: UUID,
        identity: owner,
        operation_key: key,
        expected_device_revision: Annotated[int, Query(ge=0)],
    ):
        return notifications.set_device(
            identity,
            did,
            operation_key,
            DeviceInput(expected_device_revision=expected_device_revision, permission="revoked"),
        )

    return router
