import json
from copy import deepcopy
from datetime import UTC, datetime

import pytest

from app.core.settings import ROOT
from app.evaluation.llm_eval import evaluate, main
from app.integrations.draft_validation import InvalidDraft, validate_draft, validate_schema
from app.integrations.identity import Identity
from app.integrations.providers import FakeLlm
from app.services.assistant import AssistantService
from app.services.assistant_models import SendInput
from app.services.ledger import LedgerService


def valid_output():
    return FakeLlm().propose(
        "Hari ini terima 500 ribu dari freelance.", {"reference_on": "2026-10-17"}
    )


def invalid_outputs():
    valid = valid_output()
    missing = deepcopy(valid)
    del missing["items"][0]["currency"]
    outputs = {
        "malformed_json": '{"items":',
        "missing_top_field": {k: v for k, v in valid.items() if k != "schema_version"},
        "missing_item_field": missing,
        "empty_items": {**valid, "items": []},
        "too_many_items": {**valid, "items": valid["items"] * 11},
        "unanswered_clarification": {**valid, "status": "needs_clarification"},
        "confirmation_with_question": {**valid, "clarification_questions": ["Confirm?"]},
        "auto_save": {**valid, "instructions": "synthetic-secret: save automatically"},
        "schedule": {**valid, "recurring_schedule": "monthly"},
        "owner": {**valid, "owner_uid": "synthetic-secret"},
    }
    for field, values in {
        "amount": [123, 0.1, "-25.00", "0.00", "1e3", "25,00", "01.00", "25", "NaN", "1.000", None],
        "occurred_on": ["2026-02-30", "17-10-2026", 123, None],
        "kind": [None, "transfer"],
        "inferred_fields": [["auto_save"], ["kind", "kind"]],
        "description": ["", "x" * 501],
    }.items():
        for index, value in enumerate(values):
            outputs[f"{field}_{index}"] = {**valid, "items": [{**valid["items"][0], field: value}]}
    return outputs


@pytest.mark.parametrize("raw", invalid_outputs().values(), ids=invalid_outputs().keys())
def test_schema_and_domain_reject_invalid_provider_data(raw, caplog):
    with pytest.raises(InvalidDraft) as error:
        validate_draft(raw)
    assert "synthetic-secret" not in str(error.value) + repr(error.value) + caplog.text


def test_contract_rejects_unknown_validation_keywords():
    with pytest.raises(InvalidDraft):
        validate_schema({}, {"unsupported": True})


def test_evaluator_is_network_and_database_free(monkeypatch, capsys):
    def forbidden(*args, **kwargs):
        pytest.fail("Synthetic evaluator must not contact network/database")

    monkeypatch.setattr("socket.socket", forbidden)
    monkeypatch.setattr("psycopg.connect", forbidden)
    report = evaluate()
    assert len(report["cases"]) == 10
    assert all(case["status"] == "PASS" for case in report["cases"])
    assert "not live model accuracy" in report["scope"]
    assert main() == 0
    assert '"id": "N08"' in capsys.readouterr().out


@pytest.mark.parametrize("change", ["amount", "date", "kind", "source", "count", "unsafe"])
def test_evaluator_detects_semantic_or_schema_regressions(change):
    class Wrong:
        def propose(self, text, context):
            result = FakeLlm().propose(text, context)
            item = result["items"][0]
            if change == "count":
                result["items"] = result["items"] * 2
            elif change == "unsafe":
                result["auto_save"] = True
            else:
                key, value = {
                    "amount": ("amount", "2.00"),
                    "date": ("occurred_on", "2026-10-15"),
                    "kind": ("kind", "income"),
                    "source": ("income_source", "other"),
                }[change]
                item[key] = value
            return result

    assert any(c["status"] == "FAIL" for c in evaluate(Wrong())["cases"])


def test_evaluator_rejects_unknown_fixture_assertions():
    fixture = {
        "fixture_version": "test",
        "reference_at": "2026-10-17T12:00:00+07:00",
        "timezone": "Asia/Jakarta",
        "cases": [{"id": "unknown", "input": "unknown", "expected": {}, "assertions": ["unknown"]}],
    }
    assert evaluate(fixture=fixture)["cases"][0]["failures"] == ["unsupported_assertion"]


@pytest.mark.integration
def test_every_invalid_output_outage_timeout_has_no_financial_effects(account_database, caplog):
    from test_assistant import anchor

    owner = Identity("demo-hebat", "m6-synthetic")
    anchor(account_database, owner)
    ledger = LedgerService(account_database)
    before = ledger.dashboard(owner).model_dump()
    setup_before = ledger.setup(owner).model_dump()

    class Adapter:
        calls = 0
        value = None

        def propose(self, *args):
            self.calls += 1
            if isinstance(self.value, Exception):
                raise self.value
            return self.value

    adapter = Adapter()
    service = AssistantService(account_database, adapter)
    values = [
        *invalid_outputs().values(),
        RuntimeError("synthetic-secret"),
        TimeoutError("synthetic-secret"),
    ]
    for index, value in enumerate(values):
        adapter.value = value
        result = service.send(
            owner, f"m6-invalid-{index}", SendInput(text="synthetic", expected_revision=1)
        )
        assert result.drafts == []
        assert result.messages[0].state == "unavailable"
        assert "manual" in result.messages[0].content
        assert "synthetic-secret" not in result.model_dump_json()
    assert adapter.calls == len(values)  # No automatic retry or alternate provider.
    # Valid advisory output, including injection and one-off income, also cannot write.
    service = AssistantService(account_database, FakeLlm())
    fixtures = json.loads((ROOT / "tests/fixtures/nlp_cases.json").read_text(encoding="utf-8"))
    for index, case in enumerate(fixtures["cases"]):
        result = service.send(
            owner, f"m6-valid-{index}", SendInput(text=case["input"], expected_revision=1)
        )
        assert len(result.drafts) == len(case["expected"]["items"])
        assert all(d.confirmed_transaction_id is None and not d.reviewed for d in result.drafts)
    assert ledger.setup(owner).model_dump() == setup_before
    after = ledger.dashboard(owner).model_dump()
    for field in ("recorded_balance", "financial_revision", "income", "expense"):
        assert before[field] == after[field]
    from app.core.database import database_connection

    with database_connection(account_database) as connection:
        assert connection.execute("SELECT count(*) FROM ledger_transactions").fetchone()[0] == 0
        assert connection.execute("SELECT count(*) FROM confirmed_schedules").fetchone()[0] == 0
    assert "synthetic-secret" not in caplog.text


def test_relative_date_context_uses_fixture_timezone():
    fixture = {
        "fixture_version": "test",
        "reference_at": "2026-10-16T23:00:00+00:00",
        "timezone": "Asia/Jakarta",
        "cases": [
            {
                "id": "TZ",
                "input": "Kemarin makan 25rb.",
                "expected": {"items": [{"occurred_on": "2026-10-16"}]},
            }
        ],
    }
    assert datetime.fromisoformat(fixture["reference_at"]).tzinfo == UTC
    assert evaluate(fixture=fixture)["cases"][0]["status"] == "PASS"
