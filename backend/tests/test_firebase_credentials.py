import json
from unittest.mock import Mock

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa

from app import launch
from app.core.settings import Settings
from app.integrations.firebase_credentials import admin_credential, check_runtime_credentials


@pytest.fixture(autouse=True)
def clean_environment(monkeypatch):
    for name in (
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        "GOOGLE_APPLICATION_CREDENTIALS",
        "FIREBASE_AUTH_EMULATOR_HOST",
    ):
        monkeypatch.delenv(name, raising=False)


@pytest.fixture
def service_account():
    # Generated synthetic key, never a real Firebase account. No network call.
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    return {
        "type": "service_account",
        "project_id": "synthetic-project",
        "client_email": "synthetic@synthetic-project.iam.gserviceaccount.com",
        "token_uri": "https://oauth2.googleapis.com/token",
        "private_key": key.private_bytes(
            serialization.Encoding.PEM,
            serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption(),
        ).decode(),
    }


def configured():
    return Settings(
        _env_file=None,
        auth_mode="firebase",
        firebase_project_id="synthetic-project",
        firebase_allowed_uids="synthetic-user",
        firebase_auth_emulator_host="",
        llm_adapter="fake",
        push_adapter="fake",
    )


def test_sealed_json_is_loaded_in_memory_without_network(monkeypatch, service_account):
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", json.dumps(service_account))
    credential = admin_credential(configured()).get_credential()
    assert credential.project_id == "synthetic-project"
    assert credential.token is None
    check_runtime_credentials(configured())


@pytest.mark.parametrize("source", ["json", "adc"])
def test_launcher_accepts_same_project_json_or_private_adc_file(
    monkeypatch, tmp_path, service_account, source
):
    if source == "json":
        monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", json.dumps(service_account))
    else:
        path = tmp_path / "synthetic.json"
        path.write_text(json.dumps(service_account))
        monkeypatch.setenv("GOOGLE_APPLICATION_CREDENTIALS", str(path))
    check_runtime_credentials(configured())


@pytest.mark.parametrize(
    "change",
    [
        {"project_id": "another-project"},
        {"type": "authorized_user"},
        {"token_uri": "https://untrusted.invalid/token"},
        {"private_key": "synthetic-secret-invalid-pem"},
    ],
)
def test_rejects_invalid_json_credentials_without_leaking_them(
    monkeypatch, service_account, change
):
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", json.dumps(service_account | change))
    with pytest.raises(ValueError) as error:
        check_runtime_credentials(configured())
    assert str(error.value) == "Firebase runtime credential configuration is invalid"
    assert "synthetic-secret" not in str(error.value)


def test_bad_json_ambiguous_source_and_emulator_are_rejected(monkeypatch, service_account):
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", "private-malformed-json")
    with pytest.raises(ValueError, match="configuration is invalid"):
        admin_credential(configured())
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", json.dumps(service_account))
    monkeypatch.setenv("GOOGLE_APPLICATION_CREDENTIALS", "private-other-source")
    with pytest.raises(ValueError, match="configuration is invalid"):
        admin_credential(configured())
    monkeypatch.delenv("GOOGLE_APPLICATION_CREDENTIALS")
    monkeypatch.setenv("FIREBASE_AUTH_EMULATOR_HOST", "127.0.0.1:9099")
    with pytest.raises(ValueError, match="must not use the emulator"):
        check_runtime_credentials(configured())


def test_wrong_project_adc_and_missing_live_source_are_rejected(
    monkeypatch, tmp_path, service_account
):
    with pytest.raises(ValueError, match="explicit deployed Firebase credential"):
        check_runtime_credentials(configured())
    path = tmp_path / "synthetic.json"
    path.write_text(json.dumps(service_account | {"project_id": "another-project"}))
    monkeypatch.setenv("GOOGLE_APPLICATION_CREDENTIALS", str(path))
    with pytest.raises(ValueError, match="configuration is invalid"):
        check_runtime_credentials(configured())


def test_launcher_stops_before_exec_when_live_source_missing(monkeypatch):
    monkeypatch.setattr(launch, "Settings", configured)
    execute = Mock()
    monkeypatch.setattr(launch.os, "execv", execute)
    with pytest.raises(SystemExit, match="Startup refused"):
        launch.main()
    execute.assert_not_called()


def test_local_fake_requires_no_google_credentials(monkeypatch):
    settings = Settings(_env_file=None, auth_mode="disabled")
    check_runtime_credentials(settings)
    monkeypatch.setenv("FIREBASE_SERVICE_ACCOUNT_JSON", "private-unused-key")
    with pytest.raises(ValueError, match="requires live authentication"):
        check_runtime_credentials(settings)
