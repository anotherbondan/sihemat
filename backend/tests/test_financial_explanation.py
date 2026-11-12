import json
from copy import deepcopy

import pytest
from test_assistant_queries import NOW
from test_planning import pure_basis
from test_release_features import BudgetStub, configured

from app.integrations.live_providers import OpenRouterLlm
from app.integrations.providers import FakeLlm
from app.services.assistant_queries import answer, route
from app.services.financial_explanation import messages, render


def evidence(kind="projection", text="Bagaimana risiko 30 hari?"):
    p, sid, occurrences, ledger, planning = pure_basis()
    result = {}
    before = deepcopy((p, occurrences, ledger, planning))
    content, _ = answer(kind, text, p, ledger, NOW, occurrences, planning, (), result)
    assert before == (p, occurrences, ledger, planning)
    return result, content


@pytest.mark.parametrize(
    "text", ["Bagaimana risiko saya?", "Likuiditas saya bagaimana?", "Uang aman?"]
)
def test_risk_routing(text):
    assert route(text) == "projection"


def test_evidence_is_minimal_and_fake_is_explicit():
    snapshot, content = evidence()
    assert set(snapshot) == {"basis", "facts"}
    assert "minimum" in " ".join(snapshot["facts"])
    assert "Saldo minimum" in content
    output = FakeLlm().explain("synthetic", snapshot, {})
    assert render(output, snapshot).startswith("### Fokus penilaian\n\n- ")
    assert "ledger" not in json.dumps(messages("synthetic", snapshot))


@pytest.mark.parametrize("ids", [["invented"], ["baseline.minimum", "baseline.minimum"], []])
def test_invalid_claims_rejected(ids):
    snapshot, _ = evidence()
    with pytest.raises(ValueError):
        render({"schema_version": "1", "evidence_ids": ids}, snapshot)


def test_free_text_claims_rejected():
    snapshot, _ = evidence()
    with pytest.raises(ValueError):
        render(
            {
                "schema_version": "1",
                "evidence_ids": ["baseline.minimum"],
                "claim": "Pasti aman 100%",
            },
            snapshot,
        )


def test_evaluator_reports_evidence_relevance():
    from app.evaluation.financial_eval import evaluate

    snapshot, _ = evidence()
    result = evaluate(
        FakeLlm(),
        [
            {
                "question": "synthetic",
                "snapshot": snapshot,
                "required_evidence": ["baseline.minimum", "baseline.coverage"],
            }
        ],
    )
    assert result == {"cases": 1, "valid": 1, "relevant": 1}


def test_scenario_comparison_is_computed():
    snapshot, content = evidence("purchase", "Kalau beli Rp500.000 besok selama 30 hari?")
    assert "comparison.impact" in snapshot["facts"]
    assert "scenario.minimum" in snapshot["facts"]
    assert "-Rp" not in content
    assert "500.000,00" in snapshot["facts"]["comparison.impact"]


def test_live_transport_selects_evidence_not_transaction_schema():
    snapshot, _ = evidence()
    settings = configured()
    seen = []

    def transport(key, payload, timeout):
        seen.append(payload)
        return {
            "model": settings.llm_primary_model,
            "provider": settings.llm_provider_response_name,
            "usage": {"cost": "0.0001"},
            "choices": [
                {
                    "finish_reason": "stop",
                    "message": {
                        "content": json.dumps(
                            {"schema_version": "1", "evidence_ids": ["baseline.minimum"]}
                        )
                    },
                }
            ],
        }

    output = OpenRouterLlm(settings, BudgetStub(), transport).explain(
        "synthetic", snapshot, {"budget_owner": "synthetic-owner"}
    )
    assert "saldo minimum" in render(output, snapshot)
    assert seen[0]["response_format"]["json_schema"]["name"] == "financial_explanation"
    assert "budget_owner" not in json.dumps(seen[0])
