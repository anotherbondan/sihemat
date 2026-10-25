import base64
import json
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from firebase_admin import auth

from app.core.database import database_connection
from app.integrations.identity import FirebaseVerifier
from app.main import create_app

pytestmark = [pytest.mark.integration, pytest.mark.auth_emulator]


@pytest.fixture
def emulator_client(account_database, monkeypatch):
    monkeypatch.setenv("FIREBASE_AUTH_EMULATOR_HOST", "127.0.0.1:9099")
    settings = account_database.model_copy(
        update={
            "auth_mode": "emulator",
            "firebase_project_id": "demo-hebat",
            "firebase_auth_emulator_host": "127.0.0.1:9099",
        }
    )
    verifier = FirebaseVerifier(settings)
    with TestClient(create_app(settings, verifier=verifier)) as client:
        yield client, verifier


def google_identity():
    # Official emulator's Google IDP JSON; not a real Google login.
    subject = "synthetic-" + uuid4().hex
    body = {
        "requestUri": "http://localhost",
        "postBody": urlencode(
            {
                "providerId": "google.com",
                "id_token": json.dumps(
                    {
                        "sub": subject,
                        "email": f"{subject}@example.invalid",
                        "email_verified": True,
                    }
                ),
            }
        ),
        "returnSecureToken": True,
    }
    request = Request(
        "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=synthetic",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urlopen(request, timeout=5) as response:
        return json.loads(response.read())


def test_real_emulator_sdk_and_database_isolate_google_identities(
    emulator_client, account_database
):
    client, _ = emulator_client
    first, second = google_identity(), google_identity()
    for user in (first, second):
        response = client.get(
            "/api/v1/profile", headers={"Authorization": f"Bearer {user['idToken']}"}
        )
        assert response.status_code == 200, response.json()
    with database_connection(account_database) as connection:
        rows = connection.execute(
            "SELECT owner_uid FROM account_profiles WHERE firebase_project_id=%s",
            ("demo-hebat",),
        ).fetchall()
    assert {row[0] for row in rows} == {first["localId"], second["localId"]}


@pytest.mark.parametrize("change", [{"exp": 1}, {"aud": "another-project"}])
def test_emulator_expired_and_wrong_project_tokens_rejected(emulator_client, change):
    client, _ = emulator_client
    token = google_identity()["idToken"]
    header, payload, signature = token.split(".")
    claims = json.loads(base64.urlsafe_b64decode(payload + "=="))
    claims.update(change)
    payload = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")
    response = client.get(
        "/api/v1/profile", headers={"Authorization": f"Bearer {header}.{payload}.{signature}"}
    )
    assert response.status_code == 401


@pytest.mark.parametrize("operation", ["disable", "revoke", "delete"])
def test_real_emulator_revocation_or_deletion_blocks_profile(emulator_client, operation):
    client, verifier = emulator_client
    user = google_identity()
    token = user["idToken"]
    assert (
        client.get("/api/v1/profile", headers={"Authorization": f"Bearer {token}"}).status_code
        == 200
    )
    if operation == "disable":
        auth.update_user(user["localId"], disabled=True, app=verifier._app)
    elif operation == "delete":
        auth.delete_user(user["localId"], app=verifier._app)
    else:
        # Emulator validSince is second-precision. Earlier synthetic issued-at
        # avoids a clock race while the SDK performs its real revocation lookup.
        header, payload, signature = token.split(".")
        claims = json.loads(base64.urlsafe_b64decode(payload + "=="))
        claims["iat"] -= 60
        payload = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")
        token = f"{header}.{payload}.{signature}"
        auth.revoke_refresh_tokens(user["localId"], app=verifier._app)
    response = client.get("/api/v1/profile", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 401
