import base64
import json
import time
from datetime import UTC, datetime, timedelta

import google.auth.credentials
import jwt
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
from firebase_admin import _auth_client, _token_gen, auth, credentials
from pydantic import SecretStr, ValidationError

from app.core.errors import ApiError
from app.core.settings import Settings
from app.integrations.identity import FirebaseVerifier, Identity
from app.main import create_app


@pytest.fixture
def signed_identity(monkeypatch):
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    now = datetime.now(UTC)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "HEBAT synthetic test")])
    certificate = (
        (
            x509.CertificateBuilder()
            .subject_name(name)
            .issuer_name(name)
            .public_key(key.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - timedelta(days=1))
            .not_valid_after(now + timedelta(days=1))
            .sign(key, hashes.SHA256())
        )
        .public_bytes(serialization.Encoding.PEM)
        .decode()
    )

    class CertificateResponse:
        status = 200
        data = json.dumps({"synthetic-key": certificate}).encode()
        headers = {}

    monkeypatch.setattr(
        _token_gen.CertificateFetchRequest,
        "__call__",
        lambda *args, **kwargs: CertificateResponse(),
    )
    monkeypatch.setattr(
        credentials.ApplicationDefault,
        "get_credential",
        lambda self: google.auth.credentials.AnonymousCredentials(),
    )
    users = {"calls": 0, "disabled": False, "valid_since": "0"}

    def get_user(self, uid):
        users["calls"] += 1
        return auth.UserRecord(
            {"localId": uid, "disabled": users["disabled"], "validSince": users["valid_since"]}
        )

    monkeypatch.setattr(_auth_client.Client, "get_user", get_user)
    verifier = FirebaseVerifier(
        Settings(
            _env_file=None,
            app_env="test",
            auth_mode="firebase",
            firebase_project_id="demo-hebat-unit",
            firebase_allowed_uids="synthetic-a",
            firebase_auth_emulator_host="",
        )
    )

    def issue(**changes):
        current = int(time.time())
        claims = {
            "aud": "demo-hebat-unit",
            "iss": "https://securetoken.google.com/demo-hebat-unit",
            "sub": "synthetic-a",
            "iat": current - 10,
            "auth_time": current - 10,
            "exp": current + 3600,
            "firebase": {"sign_in_provider": "google.com"},
            **changes,
        }
        return jwt.encode(claims, key, algorithm="RS256", headers={"kid": "synthetic-key"})

    yield verifier, issue, users
    verifier.close()


def test_real_sdk_accepts_signed_token_and_checks_revocation(signed_identity):
    verifier, issue, users = signed_identity
    assert verifier.verify(issue()) == Identity("demo-hebat-unit", "synthetic-a")
    assert users["calls"] == 1


@pytest.mark.parametrize(
    "changes",
    [
        {"aud": "different-project"},
        {"iss": "https://attacker.invalid"},
        {"exp": 1},
        {"iat": 9999999999},
        {"sub": ""},
    ],
)
def test_real_sdk_rejects_invalid_claims(signed_identity, changes):
    verifier, issue, _ = signed_identity
    with pytest.raises(ApiError) as error:
        verifier.verify(issue(**changes))
    assert error.value.status == 401


def test_tampering_signature_is_rejected_by_real_sdk(signed_identity):
    verifier, issue, _ = signed_identity
    header, payload, signature = issue().split(".")
    claims = json.loads(base64.urlsafe_b64decode(payload + "=="))
    claims["sub"] = "synthetic-b"
    payload = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")
    with pytest.raises(ApiError) as error:
        verifier.verify(f"{header}.{payload}.{signature}")
    assert error.value.status == 401


@pytest.mark.parametrize("state", ["disabled", "revoked"])
def test_real_sdk_rejects_disabled_and_revoked_users(signed_identity, state):
    verifier, issue, users = signed_identity
    if state == "disabled":
        users["disabled"] = True
    else:
        users["valid_since"] = str(int(time.time()) + 20)
    with pytest.raises(ApiError) as error:
        verifier.verify(issue())
    assert error.value.status == 401


def test_google_provider_and_pilot_membership_required(signed_identity):
    verifier, issue, _ = signed_identity
    for changes, code in [
        ({"sub": "synthetic-not-in-pilot"}, "PILOT_ACCESS_DENIED"),
        ({"firebase": {"sign_in_provider": "password"}}, "GOOGLE_REQUIRED"),
    ]:
        with pytest.raises(ApiError) as error:
            verifier.verify(issue(**changes))
        assert error.value.status == 403
        assert error.value.code == code


def test_emulator_environment_cannot_weaken_live_verification(signed_identity, monkeypatch):
    verifier, issue, _ = signed_identity
    monkeypatch.setenv("FIREBASE_AUTH_EMULATOR_HOST", "127.0.0.1:9099")
    with pytest.raises(ApiError) as error:
        verifier.verify(issue())
    assert error.value.status == 503


@pytest.mark.parametrize(
    "changes",
    [
        {"auth_mode": "firebase"},
        {"auth_mode": "firebase", "firebase_project_id": "demo-hebat", "firebase_allowed_uids": ""},
        {
            "auth_mode": "firebase",
            "firebase_project_id": "demo-hebat",
            "firebase_allowed_uids": "a",
            "firebase_auth_emulator_host": "127.0.0.1:9099",
        },
        {
            "auth_mode": "emulator",
            "firebase_project_id": "real-project",
            "firebase_auth_emulator_host": "127.0.0.1:9099",
        },
        {
            "auth_mode": "emulator",
            "firebase_project_id": "demo-hebat",
            "firebase_auth_emulator_host": "remote.invalid:9099",
        },
    ],
)
def test_unsafe_identity_configuration_rejected(changes):
    with pytest.raises(ValidationError):
        Settings(_env_file=None, **changes)


def test_injected_identity_verifier_is_not_a_development_bypass():
    with pytest.raises(ValueError, match="test-only"):
        create_app(Settings(_env_file=None, app_env="development"), verifier=object())


def test_wildcard_allowlist_permits_any_authenticated_google_user(signed_identity):
    verifier, issue, _ = signed_identity
    verifier.settings = Settings(
        _env_file=None,
        app_env="test",
        auth_mode="firebase",
        firebase_project_id="demo-hebat-unit",
        firebase_allowed_uids="*",
        firebase_auth_emulator_host="",
    )
    identity = verifier.verify(issue(sub="synthetic-arbitrary-user"))
    assert identity.uid == "synthetic-arbitrary-user"


@pytest.mark.parametrize(
    "changes,status",
    [
        ({"aud": "different-project"}, 401),
        ({"exp": 1}, 401),
        ({"firebase": {"sign_in_provider": "password"}}, 403),
    ],
)
def test_wildcard_still_requires_valid_google_identity(signed_identity, changes, status):
    verifier, issue, _ = signed_identity
    verifier.settings = verifier.settings.model_copy(
        update={"firebase_allowed_uids": SecretStr("*")}
    )
    with pytest.raises(ApiError) as error:
        verifier.verify(issue(**changes))
    assert error.value.status == status


@pytest.mark.parametrize("state", ["disabled", "revoked"])
def test_wildcard_still_rejects_disabled_or_revoked_users(signed_identity, state):
    verifier, issue, users = signed_identity
    verifier.settings = verifier.settings.model_copy(
        update={"firebase_allowed_uids": SecretStr("*")}
    )
    if state == "disabled":
        users["disabled"] = True
    else:
        users["valid_since"] = str(int(time.time()) + 20)
    with pytest.raises(ApiError) as error:
        verifier.verify(issue())
    assert error.value.status == 401


def test_empty_comma_allowlist_cannot_enable_live_access():
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            auth_mode="firebase",
            firebase_project_id="demo-hebat",
            firebase_allowed_uids=", , ",
            firebase_auth_emulator_host="",
        )


def test_provider_outage_is_generic_unavailable_not_another_identity(signed_identity, monkeypatch):
    verifier, issue, _ = signed_identity

    def outage(*args, **kwargs):
        raise RuntimeError("private-secret must never reach response")

    monkeypatch.setattr(auth, "verify_id_token", outage)
    with pytest.raises(ApiError) as error:
        verifier.verify(issue())
    assert error.value.status == 503
    assert "private-secret" not in str(error.value)
