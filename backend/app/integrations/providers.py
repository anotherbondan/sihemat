"""Local fake seams only. No provider SDK, storage, ledger or arithmetic access."""

from dataclasses import dataclass
from typing import Protocol


class LlmAdapter(Protocol):
    def propose(self, text: str) -> dict: ...


class SttAdapter(Protocol):
    def transcribe(self, audio: bytes) -> str: ...


@dataclass(frozen=True)
class PushReceipt:
    simulated: bool
    delivered: bool


class PushAdapter(Protocol):
    def send(self, token: str, event_id: str) -> PushReceipt: ...


class FakeLlm:
    def propose(self, text: str) -> dict:
        # Fixed synthetic output, not a parser or an authoritative transaction.
        return {
            "schema_version": "0.1",
            "status": "needs_clarification",
            "items": [
                {
                    "kind": None,
                    "amount": None,
                    "currency": "IDR",
                    "occurred_on": None,
                    "description": "Draf sintetis dari adapter fake",
                    "category": None,
                    "income_source": None,
                    "essentiality": None,
                    "inferred_fields": [],
                }
            ],
            "clarification_questions": ["Periksa nominal, arah dan tanggal transaksi."],
        }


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
