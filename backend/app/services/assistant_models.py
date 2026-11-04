"""Typed untrusted advisory data and separate user review/confirmation contracts."""

import re
from datetime import date, datetime, time
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID
from zoneinfo import ZoneInfo

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator, model_validator

from app.services.ledger import Dashboard, Input

Essentiality = Literal["mandatory", "flexible", "unspecified"]
InferredField = Literal[
    "kind", "amount", "occurred_on", "category", "income_source", "essentiality"
]


class Strict(BaseModel):
    model_config = ConfigDict(extra="forbid")


class AdvisoryItem(Strict):
    kind: Literal["income", "expense"] | None
    amount: Annotated[str, Field(pattern=r"^(0|[1-9][0-9]{0,17})\.[0-9]{2}$")] | None
    currency: Literal["IDR"]
    occurred_on: date | None
    description: str = Field(min_length=1, max_length=500)
    category: str | None = Field(min_length=1, max_length=80)
    income_source: str | None = Field(min_length=1, max_length=120)
    essentiality: Essentiality | None
    inferred_fields: list[InferredField] = Field(json_schema_extra={"uniqueItems": True})

    @field_validator("amount")
    @classmethod
    def positive(cls, value):
        if value is not None and Decimal(value) <= 0:
            raise ValueError("Positive amount required")
        return value

    @field_validator("occurred_on", mode="before")
    @classmethod
    def explicit_date(cls, value):
        if value is None or type(value) is date:
            return value
        if not isinstance(value, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", value):
            raise ValueError("ISO local date required")
        return value

    @field_validator("inferred_fields")
    @classmethod
    def unique_fields(cls, value):
        if len(set(value)) != len(value):
            raise ValueError("Duplicate inferred fields")
        return value


class Extraction(Strict):
    schema_version: Literal["0.1"]
    status: Literal["needs_clarification", "needs_confirmation"]
    items: list[AdvisoryItem] = Field(min_length=1, max_length=10)
    clarification_questions: list[Annotated[str, Field(min_length=1, max_length=300)]] = Field(
        max_length=8
    )

    @model_validator(mode="after")
    def consistent(self):
        if any(not 1 <= len(q) <= 300 for q in self.clarification_questions):
            raise ValueError("Invalid question length")
        if self.status == "needs_confirmation" and (
            self.clarification_questions
            or any(i.kind is None or i.amount is None or i.occurred_on is None for i in self.items)
        ):
            raise ValueError("Incomplete confirmation proposal")
        if self.status == "needs_clarification" and not self.clarification_questions:
            raise ValueError("Question required")
        return self


class ConversationInput(Input):
    title: str = Field(default="Percakapan", min_length=1, max_length=80)


class SendInput(Input):
    text: str = Field(min_length=1, max_length=4000)
    input_kind: Literal["text", "voice_transcript"] = "text"
    intent: Literal["auto", "transaction", "insight"] = "auto"
    period_start: date | None = None
    period_end: date | None = None

    @field_validator("text")
    @classmethod
    def nonblank(cls, value):
        if not value.strip():
            raise ValueError("Nonblank text required")
        return value


class DraftCreateInput(SendInput):
    conversation_id: UUID | None = None
    intent: Literal["transaction"] = "transaction"


class DraftEditInput(Input):
    expected_draft_version: int = Field(ge=1, strict=True)
    item: AdvisoryItem
    occurred_at: AwareDatetime | None

    @field_validator("occurred_at", mode="before")
    @classmethod
    def explicit_time(cls, value):
        if value is None:
            return None
        return Input.explicit_time(value)


class DraftConfirmInput(Input):
    expected_draft_version: int = Field(ge=1, strict=True)


class Conversation(BaseModel):
    id: UUID
    title: str
    created_at: datetime


class Draft(BaseModel):
    id: UUID
    conversation_id: UUID
    message_id: UUID
    item: AdvisoryItem
    occurred_at: datetime | None
    time_source: Literal["date_proposal", "user_timestamp", "unresolved"]
    draft_version: int
    base_financial_revision: int
    reference_at: datetime
    timezone: str
    expires_at: datetime
    reviewed: bool
    status: Literal["needs_clarification", "needs_confirmation", "stale", "expired", "confirmed"]
    issues: list[str]
    confirmed_transaction_id: UUID | None


class Message(BaseModel):
    id: UUID
    role: Literal["user", "assistant"]
    content: str
    state: Literal["processing", "ready", "unavailable"]
    reference_at: datetime
    base_financial_revision: int
    insight: Dashboard | None
    draft_ids: list[UUID]
    provider_metadata: dict


class AssistantResponse(BaseModel):
    financial_revision: int
    conversation: Conversation | None = None
    conversations: list[Conversation] | None = None
    messages: list[Message] | None = None
    drafts: list[Draft] | None = None
    draft: Draft | None = None
    deleted_id: UUID | None = None
    next_cursor: str | None = None
    selection_order: Literal["created_at_desc"] | None = None


def effective_proposal(item, profile, reference):
    if item.occurred_on is None or profile["opening_at"] is None:
        return None
    zone = ZoneInfo(profile["timezone"])
    today = reference.astimezone(zone).date()
    day = item.occurred_on
    if day > today or day <= profile["opening_at"].astimezone(zone).date():
        return None
    return reference if day == today else datetime.combine(day, time(12), zone)


def draft_view(row, profile, now):
    item = AdvisoryItem.model_validate(row["proposal"])
    issues = []
    if any(v is None for v in (item.kind, item.amount, item.occurred_on, row["occurred_at"])):
        issues.append("required_fields_or_effective_time_missing")
    if row["occurred_at"] is not None:
        if (
            profile["opening_at"] is None
            or not profile["opening_at"] < row["occurred_at"] <= now
            or row["occurred_at"].astimezone(ZoneInfo(row["timezone"])).date() != item.occurred_on
        ):
            issues.append("effective_time_outside_ledger_or_local_date")
    status = "needs_clarification" if issues else "needs_confirmation"
    if row["base_financial_revision"] != profile["financial_revision"]:
        status = "stale"
    if row["expires_at"] <= now:
        status = "expired"
    if row["confirmed_transaction_id"] is not None:
        status = "confirmed"
    return Draft(
        **{k: row[k] for k in Draft.model_fields if k not in ("item", "issues", "status")},
        item=item,
        issues=issues,
        status=status,
    )
