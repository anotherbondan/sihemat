"""Validated local baseline settings; secrets never appear in repr/errors."""

from pathlib import Path
from typing import Literal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

ROOT = Path(__file__).resolve().parents[3]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=ROOT / ".env", extra="ignore", hide_input_in_errors=True
    )

    # Participant/production startup remains unsupported until release gates pass.
    app_env: Literal["development", "test"] = "development"
    app_timezone: str = "Asia/Jakarta"
    postgres_host: str = "127.0.0.1"
    postgres_port: int = Field(default=15432, ge=1, le=65535)
    postgres_db: str = "hebat_dev"
    postgres_user: str = "hebat_dev"
    postgres_password: SecretStr = SecretStr("")
    database_url: SecretStr | None = None
    database_schema: str = Field(default="public", pattern=r"^[a-z][a-z0-9_]{0,62}$")
    redis_url: SecretStr | None = None
    redis_host: str = "127.0.0.1"
    redis_port: int = Field(default=6379, ge=1, le=65535)
    llm_adapter: Literal["fake"] = "fake"
    stt_adapter: Literal["fake"] = "fake"
    push_adapter: Literal["fake"] = "fake"
    auth_mode: Literal["disabled", "firebase", "emulator"] = "disabled"
    firebase_project_id: str = ""
    firebase_allowed_uids: SecretStr = SecretStr("")
    firebase_auth_emulator_host: str = ""

    @model_validator(mode="after")
    def auth_configuration(self):
        if self.database_schema.startswith("pg_"):
            raise ValueError("Reserved database schema")
        if self.auth_mode != "disabled" and not self.firebase_project_id:
            raise ValueError("FIREBASE_PROJECT_ID is required for authentication")
        if self.auth_mode == "firebase":
            if self.firebase_auth_emulator_host:
                raise ValueError("Live Firebase must not use the authentication emulator")
            allowed = {
                value.strip()
                for value in self.firebase_allowed_uids.get_secret_value().split(",")
                if value.strip()
            }
            if not allowed:
                raise ValueError("Live pilot authentication requires a UID allowlist")
        if self.auth_mode == "emulator":
            if self.app_env not in {"development", "test"}:
                raise ValueError("Authentication emulator is local-only")
            if not self.firebase_project_id.startswith("demo-"):
                raise ValueError("Authentication emulator requires a demo project")
            if self.firebase_auth_emulator_host not in {"127.0.0.1:9099", "localhost:9099"}:
                raise ValueError("Authentication emulator must use local port 9099")
        return self

    @field_validator("app_timezone")
    @classmethod
    def valid_timezone(cls, value: str) -> str:
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError) as exc:
            raise ValueError("APP_TIMEZONE must be an IANA timezone") from exc
        return value
