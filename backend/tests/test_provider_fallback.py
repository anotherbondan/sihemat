import json
from decimal import Decimal

import pytest
from pydantic import ValidationError
from test_release_features import BudgetStub, configured

from app.integrations.live_providers import DraftProviderError, OpenRouterLlm
from app.integrations.providers import FakeLlm


def fallback_settings(**overrides):
    return configured(
        **(
            {
                "llm_fallback_model": "deepseek/deepseek-v4-flash",
                "llm_fallback_reviewed": True,
                "llm_fallback_context_tokens": 1048576,
                "llm_fallback_input_usd_per_token": "0.00000009",
                "llm_fallback_output_usd_per_token": "0.00000018",
            }
            | overrides
        )
    )


def completion(model, provider):
    return {
        "model": model,
        "provider": provider,
        "usage": {"cost": Decimal("0.0001")},
        "choices": [
            {
                "finish_reason": "stop",
                "message": {"content": json.dumps(FakeLlm().propose("unknown"))},
            }
        ],
    }


@pytest.mark.parametrize(
    "category,status",
    [("timeout", None), ("model_unavailable", 404)]
    + [("http_error", status) for status in (408, 429, 500, 502, 503, 504, 529)],
)
def test_only_availability_failures_use_one_pinned_zdr_fallback(category, status):
    calls = []
    usage = BudgetStub()
    settings = fallback_settings()

    def transport(key, payload, timeout):
        calls.append(payload)
        if len(calls) == 1:
            raise DraftProviderError(category, status)
        return completion(settings.llm_fallback_model, "DeepInfra")

    result = OpenRouterLlm(settings, usage, transport).propose(
        "synthetic", {"budget_owner": "owner"}
    )
    assert [call["model"] for call in calls] == [
        settings.llm_primary_model,
        settings.llm_fallback_model,
    ]
    assert len(usage.reservations) == 2
    assert usage.reservations[1][1] == Decimal("0.18874368")
    assert calls[1]["provider"] == {
        "only": ["deepinfra/fp8"],
        "order": ["deepinfra/fp8"],
        "allow_fallbacks": False,
        "require_parameters": True,
        "data_collection": "deny",
        "zdr": True,
    }
    assert calls[1]["reasoning"] == {"enabled": False}
    assert result.metadata["fallback_used"] is True
    assert result.metadata["model"] == settings.llm_fallback_model
    assert result.metadata["provider"] == "DeepInfra"
    assert calls[0]["messages"] == calls[1]["messages"]
    assert "HEBAT" in calls[0]["messages"][0]["content"]
    assert result.metadata["prompt_version"] == "hebat-id-v2"


@pytest.mark.parametrize(
    "category,status",
    [
        ("account_privacy_conflict", 404),
        ("routing_policy_conflict", 503),
        ("schema_constraint_rejected", 400),
        ("invalid_draft", 200),
        ("usage_accounting_error", None),
        ("network_error", None),
    ]
    + [("http_error", status) for status in (400, 401, 402, 403, 404, 422)],
)
def test_configuration_privacy_billing_and_validation_failures_do_not_fallback(category, status):
    calls = []

    def transport(*args):
        calls.append(True)
        raise DraftProviderError(category, status)

    with pytest.raises(DraftProviderError):
        OpenRouterLlm(fallback_settings(), BudgetStub(), transport).propose(
            "synthetic", {"budget_owner": "owner"}
        )
    assert len(calls) == 1


def test_fallback_failure_stops_after_two_attempts_and_reports_actual_attempted_model():
    calls = []

    def transport(*args):
        calls.append(True)
        raise DraftProviderError("http_error", 503)

    with pytest.raises(DraftProviderError) as error:
        OpenRouterLlm(fallback_settings(), BudgetStub(), transport).propose(
            "synthetic", {"budget_owner": "owner"}
        )
    assert len(calls) == 2
    assert error.value.fallback_attempted is True
    assert error.value.attempted_model == "deepseek/deepseek-v4-flash"


def test_primary_success_never_calls_fallback():
    calls = []
    settings = fallback_settings()

    def transport(key, payload, timeout):
        calls.append(payload)
        return completion(settings.llm_primary_model, settings.llm_provider_response_name)

    result = OpenRouterLlm(settings, BudgetStub(), transport).propose(
        "synthetic", {"budget_owner": "owner"}
    )
    assert len(calls) == 1
    assert result.metadata["fallback_used"] is False


def test_fallback_activation_requires_review_and_invalidates_previous_notice():
    with pytest.raises(ValidationError):
        fallback_settings(llm_fallback_reviewed=False)
    with pytest.raises(ValidationError):
        fallback_settings(llm_fallback_model="unknown-model")
    assert fallback_settings().notice_version != configured().notice_version


@pytest.mark.integration
def test_fallback_notice_discloses_processor_and_requires_new_acceptance(account_database):
    from app.integrations.identity import Identity
    from app.services.accounts import AccountService

    owner = Identity("synthetic", "fallback-notice")
    before = AccountService(account_database)
    before.accept(owner, account_database.notice_version)
    enabled = account_database.model_copy(
        update={"llm_fallback_model": "deepseek/deepseek-v4-flash"}
    )
    notice = AccountService(enabled).notice(owner)
    assert notice["accepted"] is False
    assert "DeepInfra" in notice["notice"] and "Zero Data Retention" in notice["notice"]
