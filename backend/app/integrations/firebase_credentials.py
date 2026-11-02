"""One private credential source for Auth, identity cleanup and FCM.

Railway can inject a sealed JSON variable; no key file is written into the image
or filesystem. Existing Application Default Credentials remain supported.
"""

import json
import os

from firebase_admin import credentials

from app.core.settings import Settings


def admin_credential(settings: Settings):
    raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT_JSON", "")
    if not raw:
        return None if settings.auth_mode == "emulator" else credentials.ApplicationDefault()
    try:
        if settings.auth_mode != "firebase" or os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"):
            raise ValueError("Ambiguous credential source")
        value = json.loads(raw)
        if (
            not isinstance(value, dict)
            or value.get("type") != "service_account"
            or value.get("project_id") != settings.firebase_project_id
            or value.get("token_uri") != "https://oauth2.googleapis.com/token"
        ):
            raise ValueError("Invalid credential configuration")
        return credentials.Certificate(value)
    except Exception:
        # JSON/PEM parser exceptions can contain private key fragments.
        raise ValueError("Firebase runtime credential configuration is invalid") from None


def check_runtime_credentials(settings: Settings):
    """Validate the deployed live source locally, without refreshing/accessing Google."""
    if settings.auth_mode != "firebase":
        if os.environ.get("FIREBASE_SERVICE_ACCOUNT_JSON"):
            raise ValueError("Live credential requires live authentication")
        return
    if os.environ.get("FIREBASE_AUTH_EMULATOR_HOST"):
        raise ValueError("Live authentication must not use the emulator")
    if not (
        os.environ.get("FIREBASE_SERVICE_ACCOUNT_JSON")
        or os.environ.get("GOOGLE_APPLICATION_CREDENTIALS")
    ):
        raise ValueError("Configure an explicit deployed Firebase credential source")
    try:
        credential = admin_credential(settings)
        google_credential = credential.get_credential()
        if google_credential.project_id != settings.firebase_project_id:
            raise ValueError("Firebase credential project mismatch")
    except Exception:
        raise ValueError("Firebase runtime credential configuration is invalid") from None
