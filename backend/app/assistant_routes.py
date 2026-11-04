"""Authenticated advisory boundary. Text can create drafts, never confirm them."""

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Response
from pydantic import BaseModel

from app.core.errors import ErrorResponse
from app.integrations.identity import Identity
from app.services.assistant import AssistantService
from app.services.assistant_models import (
    AssistantResponse,
    ConversationInput,
    DraftConfirmInput,
    DraftCreateInput,
    DraftEditInput,
    Essentiality,
    SendInput,
)
from app.services.ledger import Mutation
from app.services.planning import owned_transaction


class TransactionDetails(BaseModel):
    financial_revision: int
    income_source: str | None
    essentiality: Essentiality | None


def assistant_router(settings, current_identity, adapter):
    service = AssistantService(settings, adapter)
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

    @router.get("/conversations", response_model=AssistantResponse)
    def conversations(
        identity: owner,
        cursor: UUID | None = None,
        limit: Annotated[int, Query(ge=1, le=100)] = 50,
        latest_only: bool = False,
    ):
        return service.conversations(identity, cursor, limit, latest_only=latest_only)

    @router.post("/conversations", response_model=AssistantResponse)
    def create(body: ConversationInput, identity: owner, operation_key: key):
        return service.create(identity, operation_key, body)

    @router.delete("/conversations/{cid}", response_model=AssistantResponse)
    def delete(cid: UUID, identity: owner, operation_key: key):
        return service.delete(identity, operation_key, cid)

    @router.get("/conversations/{cid}/messages", response_model=AssistantResponse)
    def messages(
        cid: UUID,
        identity: owner,
        cursor: Annotated[int | None, Query(ge=1)] = None,
        limit: Annotated[int, Query(ge=1, le=100)] = 50,
    ):
        return service.messages(identity, cid, cursor, limit)

    @router.post("/conversations/{cid}/messages", response_model=AssistantResponse)
    def send(cid: UUID, body: SendInput, identity: owner, operation_key: key):
        return service.send(identity, operation_key, body, cid)

    @router.post("/transaction-drafts", response_model=AssistantResponse)
    def extract(body: DraftCreateInput, identity: owner, operation_key: key):
        return service.send(identity, operation_key, body, body.conversation_id)

    @router.get("/transaction-drafts", response_model=AssistantResponse)
    def drafts(
        identity: owner,
        conversation_id: UUID | None = None,
        cursor: UUID | None = None,
        limit: Annotated[int, Query(ge=1, le=100)] = 50,
    ):
        return service.drafts(identity, conversation_id, cursor, limit)

    @router.get("/transaction-drafts/{did}", response_model=AssistantResponse)
    def draft(did: UUID, identity: owner):
        return service.draft(identity, did)

    @router.patch("/transaction-drafts/{did}", response_model=AssistantResponse)
    def edit(did: UUID, body: DraftEditInput, identity: owner, operation_key: key):
        return service.edit(identity, operation_key, did, body)

    @router.post("/transaction-drafts/{did}/confirm", response_model=Mutation)
    def confirm(did: UUID, body: DraftConfirmInput, identity: owner, operation_key: key):
        return service.confirm(identity, operation_key, did, body)

    @router.get("/transactions/{item_id}/details", response_model=TransactionDetails)
    def details(item_id: UUID, identity: owner):
        def read(c, p, o):
            row = owned_transaction(c, o, item_id)
            return TransactionDetails(
                financial_revision=p["financial_revision"],
                income_source=row["income_source"],
                essentiality=row["essentiality"],
            )

        return service.run(identity, read)

    return router
