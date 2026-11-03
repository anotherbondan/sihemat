import json
from io import BytesIO
from urllib.error import HTTPError, URLError

import pytest
from test_release_features import BudgetStub, configured

from app.integrations import live_providers as live
from app.integrations.draft_validation import (
    InvalidDraft,
    draft_schema,
    provider_draft_schema,
    validate_draft,
)
from app.integrations.providers import FakeLlm


def test_provider_schema_is_structural_and_does_not_weaken_authoritative_validation():
    contract_before = json.dumps(draft_schema(), sort_keys=True)
    provider = provider_draft_schema()
    assert provider["required"] == draft_schema()["required"]
    assert provider["additionalProperties"] is False
    assert provider["properties"]["schema_version"] == {"type": "string", "enum": ["0.1"]}
    assert provider["properties"]["items"]["items"]["properties"]["currency"] == {
        "type": "string",
        "enum": ["IDR"],
    }
    assert (
        provider["properties"]["status"]["enum"] == draft_schema()["properties"]["status"]["enum"]
    )
    assert provider["properties"]["status"]["type"] == "string"
    assert provider["properties"]["items"]["items"]["properties"]["essentiality"] == {
        "anyOf": [
            {"type": "string", "enum": ["mandatory", "flexible", "unspecified"]},
            {"type": "null"},
        ]
    }
    assert (
        provider["properties"]["items"]["items"]["required"]
        == (draft_schema()["properties"]["items"]["items"]["required"])
    )
    assert '"pattern"' not in json.dumps(provider)
    assert '"maxLength"' not in json.dumps(provider)
    assert '"maxItems"' not in json.dumps(provider)
    assert json.dumps(draft_schema(), sort_keys=True) == contract_before
    valid = FakeLlm().propose("unknown")
    for field, value in [
        ("amount", "1.2"),
        ("occurred_on", "2026-02-30"),
        ("description", "x" * 501),
    ]:
        invalid = json.loads(json.dumps(valid))
        invalid["items"][0][field] = value
        with pytest.raises((InvalidDraft, ValueError)):
            validate_draft(invalid)
    invalid = dict(valid, items=valid["items"] * 11)
    with pytest.raises((InvalidDraft, ValueError)):
        validate_draft(invalid)
    provider["required"].clear()
    assert json.dumps(draft_schema(), sort_keys=True) == contract_before


@pytest.mark.parametrize("status", [400, 401, 402, 403, 404, 408, 422, 429, 500, 502, 503, 529])
def test_http_failures_keep_status_without_leaking_body_or_retrying(monkeypatch, status, caplog):
    calls = []

    class Opener:
        def open(self, request, timeout):
            calls.append(request)
            assert request.full_url == "https://openrouter.ai/api/v1/chat/completions"
            assert request.method == "POST"
            assert request.get_header("Authorization") == "Bearer synthetic-secret"
            assert request.get_header("Content-type") == "application/json"
            raise HTTPError(
                request.full_url,
                status,
                "private-details",
                {},
                BytesIO(b'{"error":{"message":"private-prompt synthetic-secret"}}'),
            )

    monkeypatch.setattr(live, "build_opener", lambda *args: Opener())
    with pytest.raises(live.DraftProviderError) as error:
        live.post_json("synthetic-secret", {"stream": False}, 10)
    assert error.value.category == "http_error"
    assert error.value.http_status == status
    assert len(calls) == 1
    assert "private" not in str(error.value) + caplog.text
    assert "synthetic-secret" not in str(error.value) + caplog.text


@pytest.mark.parametrize(
    "message,category",
    [
        (
            "0 endpoints: ZDR violation (account settings): 1 endpoint excluded",
            "account_privacy_conflict",
        ),
        ("Model not found", "http_error"),
    ],
)
def test_privacy_diagnosis_uses_body_evidence_not_404_alone(message, category):
    error = HTTPError(
        "https://openrouter.ai",
        404,
        "ignored",
        {},
        BytesIO(json.dumps({"error": {"message": message}}).encode()),
    )
    result = live.http_failure(error)
    assert result.category == category
    assert result.http_status == 404
    assert message not in str(result)


def test_schema_compiler_rejection_is_distinct_without_exposing_upstream_text():
    body = {
        "error": {
            "message": "Provider returned error",
            "metadata": {
                "raw": '{"error":{"message":"The specified schema produces a constraint that has '
                'too many states for serving. private-details"}}'
            },
        }
    }
    error = HTTPError(
        "https://openrouter.ai", 400, "ignored", {}, BytesIO(json.dumps(body).encode())
    )
    result = live.http_failure(error)
    assert result.category == "schema_constraint_rejected"
    assert result.http_status == 400
    assert "private-details" not in str(result)


@pytest.mark.parametrize(
    "failure,category",
    [
        (TimeoutError("private"), "timeout"),
        (URLError(TimeoutError("private")), "timeout"),
        (URLError(OSError("private DNS/TLS details")), "network_error"),
    ],
)
def test_transport_failures_are_safe_and_classified(monkeypatch, failure, category):
    class Opener:
        def open(self, *args, **kwargs):
            raise failure

    monkeypatch.setattr(live, "build_opener", lambda *args: Opener())
    with pytest.raises(live.DraftProviderError) as error:
        live.post_json("synthetic-secret", {}, 10)
    assert error.value.category == category
    assert error.value.http_status is None
    assert "private" not in str(error.value)


@pytest.mark.parametrize(
    "response,category",
    [
        ([], "invalid_response_shape"),
        ({"error": {"message": "private"}}, "provider_error_response"),
        ({"usage": {}}, "missing_usage"),
    ],
)
def test_success_status_with_invalid_response_is_controlled(response, category):
    def transport(*args):
        return response

    with pytest.raises(live.DraftProviderError) as error:
        live.OpenRouterLlm(configured(), BudgetStub(), transport).propose(
            "synthetic text", {"budget_owner": "synthetic-owner"}
        )
    assert error.value.category == category
    assert error.value.http_status == 200


def test_accounting_failure_is_distinct_and_never_calls_transport():
    class Usage:
        def reserve(self, *args):
            raise RuntimeError("private database credentials")

    calls = []
    with pytest.raises(live.DraftProviderError) as error:
        live.OpenRouterLlm(configured(), Usage(), lambda *args: calls.append(True)).propose(
            "synthetic text", {"budget_owner": "synthetic-owner"}
        )
    assert error.value.category == "usage_accounting_error"
    assert calls == []
    assert "private" not in str(error.value)
