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
                # Same transaction lock as account deletion prevents a racing bootstrap.
                from app.services.accounts import account_lock, ensure_not_deleted

                owner = (identity.project_id, identity.uid)
                account_lock(connection, owner)
                ensure_not_deleted(connection, owner)
                if connection.execute(
                    "SELECT 1 FROM study_lifecycle WHERE firebase_project_id=%s "
                    "AND research_completed_at<=CURRENT_TIMESTAMP",
                    (identity.project_id,),
                ).fetchone():
                    raise ApiError(
                        410,
                        "STUDY_COMPLETED",
                        "Penelitian sudah selesai. Hubungi peneliti untuk "
                        "bantuan atau penghapusan akun.",
                    )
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
                    SELECT timezone, financial_revision,
                      (opening_at IS NOT NULL AND safe_balance IS NOT NULL AND EXISTS (
                        SELECT 1 FROM warning_preferences w WHERE
                        w.firebase_project_id=p.firebase_project_id AND w.owner_uid=p.owner_uid)
                       AND (SELECT count(*) FROM planning_status s WHERE
                        s.firebase_project_id=p.firebase_project_id AND s.owner_uid=p.owner_uid
                        AND s.unknown_details IS NULL AND s.confirmed_through >=
                        (CURRENT_TIMESTAMP AT TIME ZONE p.timezone)::date)=2) AS onboarding_complete
                    FROM account_profiles p WHERE firebase_project_id = %s AND owner_uid = %s
                """,
                    (identity.project_id, identity.uid),
                ).fetchone()
        except (psycopg.Error, RuntimeError):
            raise ApiError(503, "PROFILE_UNAVAILABLE", "Profil sementara tidak tersedia.") from None
        if row is None:
            raise ApiError(503, "PROFILE_UNAVAILABLE", "Profil sementara tidak tersedia.")
        return Profile(timezone=row[0], financial_revision=row[1], onboarding_complete=row[2])
