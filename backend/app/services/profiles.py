"""Nonfinancial account bootstrap and owner-scoped read."""

import psycopg
from pydantic import BaseModel, ConfigDict

from app.core.database import database_connection
from app.core.errors import ApiError
from app.core.settings import Settings
from app.integrations.identity import Identity


class Profile(BaseModel):
    model_config = ConfigDict(extra="forbid")
    timezone: str
    financial_revision: int
    onboarding_complete: bool


class ProfileService:
    def __init__(self, settings: Settings):
        self.settings = settings

    def get(self, identity: Identity) -> Profile:
        try:
            with database_connection(self.settings) as connection:
                connection.execute(
                    """
                    INSERT INTO account_profiles (firebase_project_id, owner_uid, timezone)
                    VALUES (%s, %s, %s)
                    ON CONFLICT (firebase_project_id, owner_uid) DO NOTHING
                """,
                    (identity.project_id, identity.uid, self.settings.app_timezone),
                )
                row = connection.execute(
                    """
                    SELECT timezone, financial_revision, onboarding_complete
                    FROM account_profiles WHERE firebase_project_id = %s AND owner_uid = %s
                """,
                    (identity.project_id, identity.uid),
                ).fetchone()
        except (psycopg.Error, RuntimeError):
            raise ApiError(503, "PROFILE_UNAVAILABLE", "Profil sementara tidak tersedia.") from None
        if row is None:
            raise ApiError(503, "PROFILE_UNAVAILABLE", "Profil sementara tidak tersedia.")
        return Profile(timezone=row[0], financial_revision=row[1], onboarding_complete=row[2])
