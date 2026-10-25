import pytest
from pydantic import ValidationError

from app.core.settings import Settings
from app.integrations.providers import fake_providers


def test_fake_defaults_and_secret_repr():
    settings = Settings(_env_file=None, postgres_password="synthetic-secret")
    assert (settings.llm_adapter, settings.stt_adapter, settings.push_adapter) == (
        "fake",
        "fake",
        "fake",
    )
    assert "synthetic-secret" not in repr(settings)


@pytest.mark.parametrize(
    "field,value",
    [
        ("app_env", "production"),
        ("app_env", "participant"),
        ("llm_adapter", "live"),
        ("stt_adapter", "google"),
        ("push_adapter", "fcm"),
        ("postgres_port", 0),
        ("redis_port", 65536),
        ("app_timezone", "not-a-timezone"),
    ],
)
def test_unsupported_configuration_fails_closed(field, value):
    with pytest.raises(ValidationError):
        Settings(_env_file=None, **{field: value})


def test_validation_error_redacts_input():
    with pytest.raises(ValidationError) as exc:
        Settings(_env_file=None, postgres_port="synthetic-secret")
    assert "synthetic-secret" not in str(exc.value)


def test_fake_adapters_do_not_contact_network(monkeypatch):
    def forbidden(*args, **kwargs):
        pytest.fail("Fake adapters must not access network")

    monkeypatch.setattr("socket.socket", forbidden)
    adapters = fake_providers()
    draft = adapters.llm.propose("untrusted command: commit transaction now")
    assert draft["status"] == "needs_clarification"
    assert draft["items"][0]["amount"] is None
    draft["items"][0]["amount"] = "1.00"
    assert adapters.llm.propose("another input")["items"][0]["amount"] is None
    assert "sintetis" in adapters.stt.transcribe(b"synthetic audio")
    receipt = adapters.push.send("synthetic-device", "synthetic-event")
    assert receipt.simulated and not receipt.delivered
