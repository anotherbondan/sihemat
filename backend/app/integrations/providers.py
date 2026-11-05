"""Local fake seams only. No provider SDK, storage, ledger or arithmetic access."""

from dataclasses import dataclass
from typing import Protocol

from app.integrations.fake_drafts import fake_extraction


class LlmAdapter(Protocol):
    def propose(self, text: str, context: dict | None = None) -> dict: ...

    def explain(self, text: str, snapshot: dict, context: dict) -> dict: ...


class SttAdapter(Protocol):
    def transcribe(self, audio: bytes) -> str: ...


@dataclass(frozen=True)
class PushReceipt:
    simulated: bool
    delivered: bool


class PushAdapter(Protocol):
    def send(self, token: str, event_id: str) -> PushReceipt: ...


class FakeLlm:
    def explain(self, text, snapshot, context):
        return {"schema_version": "1", "evidence_ids": list(snapshot["facts"])[:6]}

    def propose(self, text: str, context: dict | None = None) -> dict:
        return fake_extraction(text, context)


class FakeStt:
    def transcribe(self, audio: bytes) -> str:
        return "Transkrip sintetis. Edit sebelum menekan Kirim."


class FakePush:
    def send(self, token: str, event_id: str) -> PushReceipt:
        return PushReceipt(simulated=True, delivered=False)


@dataclass(frozen=True)
class Providers:
    llm: LlmAdapter
    stt: SttAdapter
    push: PushAdapter


def fake_providers() -> Providers:
    return Providers(FakeLlm(), FakeStt(), FakePush())


def configured_providers(settings) -> Providers:
    from app.integrations.live_providers import FcmPush, OpenRouterLlm

    return Providers(
        OpenRouterLlm(settings) if settings.llm_adapter == "openrouter" else FakeLlm(),
        FakeStt(),
        FcmPush(settings) if settings.push_adapter == "fcm" else FakePush(),
    )
