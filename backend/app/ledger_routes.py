"""Authenticated typed ledger HTTP boundary."""

from datetime import date
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Response
from pydantic import AwareDatetime

from app.core.errors import ErrorResponse
from app.integrations.identity import Identity
from app.services.ledger import (
    Dashboard,
    LedgerService,
    Mutation,
    Onboarding,
    OpeningInput,
    TransactionInput,
    TransactionPage,
)
from app.services.transaction_report import TransactionReport


def ledger_router(settings, current_identity):
    service = LedgerService(settings)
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
        responses={status: {"model": ErrorResponse} for status in (401, 403, 404, 409, 422, 503)},
    )

    @router.get("/onboarding", response_model=Onboarding)
    def get_onboarding(identity: owner):
        return service.setup(identity)

    @router.put("/onboarding", response_model=Mutation)
    def put_onboarding(body: OpeningInput, identity: owner, operation_key: key):
        return service.write(identity, operation_key, "onboarding", body)

    @router.get("/dashboard", response_model=Dashboard)
    def dashboard(
        identity: owner, period_start: date | None = None, period_end: date | None = None
    ):
        return service.dashboard(identity, period_start, period_end)

    @router.get("/transactions", response_model=TransactionPage)
    def transactions(
        identity: owner,
        start: AwareDatetime | None = None,
        end: AwareDatetime | None = None,
        category: Annotated[str | None, Query(max_length=80)] = None,
        cursor: Annotated[str | None, Query(max_length=128)] = None,
        limit: Annotated[int, Query(ge=1, le=100)] = 50,
    ):
        return service.list(identity, start, end, category, cursor, limit)

    @router.get("/transaction-report", response_model=TransactionReport)
    def transaction_report(identity: owner, month: date | None = None):
        return service.report(identity, month)

    @router.post("/transactions", response_model=Mutation)
    def create(body: TransactionInput, identity: owner, operation_key: key):
        return service.write(identity, operation_key, "create", body)

    @router.patch("/transactions/{item_id}", response_model=Mutation)
    def update(item_id: UUID, body: TransactionInput, identity: owner, operation_key: key):
        return service.write(identity, operation_key, f"update:{item_id}", body, item_id)

    @router.delete("/transactions/{item_id}", response_model=Mutation)
    def delete(
        item_id: UUID,
        identity: owner,
        operation_key: key,
        expected_revision: Annotated[int, Query(ge=0)],
    ):
        return service.write(
            identity,
            operation_key,
            f"delete:{item_id}",
            {"expected_revision": expected_revision},
            item_id,
        )

    return router
