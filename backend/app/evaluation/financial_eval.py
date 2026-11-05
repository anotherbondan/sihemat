"""Evidence-selection evaluator; scores are not real-model accuracy claims."""

from app.services.financial_explanation import render


def evaluate(adapter, cases):
    results = []
    for case in cases:
        try:
            output = adapter.explain(case["question"], case["snapshot"], case.get("context", {}))
            render(output, case["snapshot"])
            selected = set(output["evidence_ids"])
            required = set(case["required_evidence"])
            results.append({"valid": True, "relevant": required <= selected})
        except Exception:
            results.append({"valid": False, "relevant": False})
    return {
        "cases": len(results),
        "valid": sum(r["valid"] for r in results),
        "relevant": sum(r["relevant"] for r in results),
    }
