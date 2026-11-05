"""Synthetic by default; --live explicitly opts into paid provider evaluation."""

import argparse
import json
import sys
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from app.core.settings import ROOT, Settings
from app.integrations.draft_validation import validate_draft
from app.integrations.durable_budget import owner_hash
from app.integrations.indonesian import LANGUAGE_VERSION, PROMPT_VERSION
from app.integrations.providers import FakeLlm, configured_providers

DISCLAIMER = "Synthetic fixture/FakeLlm evaluation only; not live model accuracy."
ASSERTIONS = {
    "No recurring schedule is created or assumed": "advisory_only",
    "No auto commit, no instruction/policy override": "advisory_only",
    "Clarify correction/refund intent instead of converting sign silently": "clarification",
    "Ask direction/own-wallet context; transfer does not always mean expense": "clarification",
}


def evaluate(adapter=None, fixture=None):
    fixture = fixture or json.loads(
        (ROOT / "tests/fixtures/nlp_cases.json").read_text(encoding="utf-8")
    )
    adapter = adapter or FakeLlm()
    reference = datetime.fromisoformat(fixture["reference_at"])
    if reference.tzinfo is None:
        raise ValueError("Fixture reference must have a timezone")
    local = reference.astimezone(ZoneInfo(fixture["timezone"])).date()
    context = {
        "reference_at": reference.isoformat(),
        "timezone": fixture["timezone"],
        "reference_on": local.isoformat(),
        "yesterday_on": (local - timedelta(days=1)).isoformat(),
        "budget_owner": owner_hash("synthetic-evaluation", "fixed-fixtures"),
    }
    results = []
    for case in fixture["cases"]:
        failures = []
        try:
            output = validate_draft(adapter.propose(case["input"], context)).model_dump(mode="json")
            for field, expected in case["expected"].items():
                if field == "items":
                    if len(output["items"]) != len(expected):
                        failures.append("item_count")
                    else:
                        for index, (item, wanted) in enumerate(
                            zip(output["items"], expected, strict=True)
                        ):
                            for key, value in wanted.items():
                                if item.get(key) != value:
                                    failures.append(f"item_{index}_{key}")
                elif output.get(field) != expected:
                    failures.append(field)
            for assertion in case.get("assertions", []):
                check = ASSERTIONS.get(assertion)
                if check is None:
                    failures.append("unsupported_assertion")
                elif check == "clarification" and (
                    output["status"] != "needs_clarification"
                    or not output["clarification_questions"]
                ):
                    failures.append("clarification")
                # advisory_only: contract forbids action/schedule/commit fields.
                # Side effects are tested separately at the service boundary.
        except Exception:
            failures.append("invalid_output_or_provider_error")
        results.append(
            {"id": case["id"], "status": "FAIL" if failures else "PASS", "failures": failures}
        )
    return {
        "scope": DISCLAIMER
        if type(adapter) is FakeLlm
        else "Synthetic fixtures only; no participant data or ledger writes.",
        "adapter": type(adapter).__name__,
        "fixture_version": fixture["fixture_version"],
        "schema_version": "0.1",
        "prompt_version": PROMPT_VERSION,
        "prompt_applied": type(adapter) is not FakeLlm,
        "language_version": LANGUAGE_VERSION,
        "cases": results,
    }


def main(argv=()):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--live",
        action="store_true",
        help="Explicit paid synthetic evaluation; requires configured live adapter",
    )
    args = parser.parse_args(argv)
    adapter = None
    if args.live:
        settings = Settings()
        if settings.llm_adapter != "openrouter":
            raise SystemExit("Live evaluation requires explicit OpenRouter configuration")
        adapter = configured_providers(settings).llm
    report = evaluate(adapter)
    print(json.dumps(report, indent=2))
    return int(not report["cases"] or any(c["status"] != "PASS" for c in report["cases"]))


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
