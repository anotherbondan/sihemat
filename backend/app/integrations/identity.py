"""Firebase Admin verifies credentials; callers never select an owner."""

import os
import time
from dataclasses import dataclass
from threading import Lock
from typing import Protocol
from uuid import uuid4

import firebase_admin
from firebase_admin import auth

from app.core.errors import ApiError
from app.core.settings import Settings
from app.integrations.firebase_credentials import admin_credential


@dataclass(frozen=True)
class Identity:
    project_id: str
    uid: str


class TokenVerifier(Protocol):
    def verify(self, token: str) -> Identity: ...
    def close(self) -> None: ...


def unauthenticated() -> ApiError:
    return ApiError(401, "UNAUTHENTICATED", "Silakan masuk kembali.")


class DisabledVerifier:
    def verify(self, token: str) -> Identity:
        raise ApiError(503, "AUTH_UNAVAILABLE", "Login belum tersedia. Coba lagi nanti.")

    def close(self) -> None:
        pass


class FirebaseVerifier:
    def __init__(self, settings: Settings):
        self.settings = settings
        self._app = None
        self._lock = Lock()

    def _check_environment(self):
        actual = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST", "")
        expected = (
            self.settings.firebase_auth_emulator_host
            if self.settings.auth_mode == "emulator"
            else ""
        )
        if actual != expected:
            # SDK reads this process-wide variable. Never silently accept unsigned
            # emulator tokens because a different mode/environment changed it.
            raise ApiError(503, "AUTH_UNAVAILABLE", "Konfigurasi login tidak tersedia.")

    def verify(self, token: str) -> Identity:
        self._check_environment()
        try:
            with self._lock:
                if self._app is None:
                    self._app = firebase_admin.initialize_app(
                        credential=admin_credential(self.settings),
                        options={"projectId": self.settings.firebase_project_id, "httpTimeout": 5},
                        name=f"hebat-{uuid4().hex}",
                    )
            claims = auth.verify_id_token(token, app=self._app, check_revoked=True)
        except (
            auth.InvalidIdTokenError,
            auth.ExpiredIdTokenError,
            auth.RevokedIdTokenError,
            auth.UserDisabledError,
            auth.UserNotFoundError,
            ValueError,
        ):
            raise unauthenticated() from None
        except Exception:
            raise ApiError(503, "AUTH_UNAVAILABLE", "Login sementara tidak tersedia.") from None

        if not isinstance(claims, dict):
            raise unauthenticated()
        # Emulator SDK intentionally skips signature/time verification. Enforce
        # temporal claims here as well; live signatures still MUST pass the SDK.
        now = int(time.time())
        for field in ("exp", "iat", "auth_time"):
            if type(claims.get(field)) is not int:
                raise unauthenticated()
        if claims["exp"] <= now or claims["iat"] > now or claims["auth_time"] > now:
            raise unauthenticated()
        project = self.settings.firebase_project_id
        uid = claims.get("sub")
        if (
            claims.get("aud") != project
            or claims.get("iss") != f"https://securetoken.google.com/{project}"
            or not isinstance(uid, str)
            or not 1 <= len(uid) <= 128
        ):
            raise unauthenticated()
        firebase_claims = claims.get("firebase")
        if (
            not isinstance(firebase_claims, dict)
            or firebase_claims.get("sign_in_provider") != "google.com"
        ):
            raise ApiError(403, "GOOGLE_REQUIRED", "Gunakan akun Google untuk masuk.")
        allowed = {
            value.strip()
            for value in self.settings.firebase_allowed_uids.get_secret_value().split(",")
            if value.strip()
        }
        if (
            "*" not in allowed
            and (self.settings.auth_mode == "firebase" or allowed)
            and uid not in allowed
        ):
            raise ApiError(403, "PILOT_ACCESS_DENIED", "Akun belum memiliki akses pilot.")
        return Identity(project, uid)

    def close(self) -> None:
        if self._app is not None:
            firebase_admin.delete_app(self._app)
            self._app = None


def token_verifier(settings: Settings) -> TokenVerifier:
    if settings.auth_mode == "disabled":
        return DisabledVerifier()
    return FirebaseVerifier(settings)
