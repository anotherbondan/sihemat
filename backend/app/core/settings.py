"""Validated local baseline settings; secrets never appear in repr/errors."""

import json
from decimal import Decimal
from hashlib import sha256
from pathlib import Path
from typing import Literal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

ROOT = Path(__file__).resolve().parents[3]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=ROOT / ".env", extra="ignore", hide_input_in_errors=True, env_ignore_empty=True
    )

    app_env: Literal["development", "test", "participant"] = "development"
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
    llm_adapter: Literal["fake", "openrouter"] = "fake"
    stt_adapter: Literal["fake"] = "fake"
    push_adapter: Literal["fake", "fcm"] = "fake"
    openrouter_api_key: SecretStr = SecretStr("")
    llm_primary_model: Literal["google/gemini-2.5-flash-lite"] = "google/gemini-2.5-flash-lite"
    llm_provider: str = ""
    llm_provider_response_name: str = ""
    # Legacy configuration accepted for rollout compatibility; never enforced.
    llm_budget_usd: Decimal | None = Field(default=None, gt=0, max_digits=20, decimal_places=12)
    llm_owner_daily_usd: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    llm_request_cap_usd: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    llm_context_tokens: int | None = Field(default=None, ge=1, le=10000000)
    llm_input_usd_per_token: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    llm_output_usd_per_token: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    llm_max_output_tokens: int = Field(default=2048, ge=1, le=8192)
    llm_timeout_seconds: int = Field(default=8, ge=1, le=10)
    llm_privacy_reviewed: bool = False
    # Zero-retention stays the default. The research owner explicitly approved
    # Google AI Studio's 55-day retention for this pilot on 2 November 2026.
    llm_provider_retention_days: Literal[0, 55] = 0
    llm_rates_reviewed: bool = False
    llm_fallback_model: Literal["deepseek/deepseek-v4-flash"] | None = None
    llm_fallback_reviewed: bool = False
    llm_fallback_context_tokens: int | None = Field(default=None, ge=1, le=10000000)
    llm_fallback_input_usd_per_token: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    llm_fallback_output_usd_per_token: Decimal | None = Field(
        default=None, gt=0, max_digits=20, decimal_places=12
    )
    study_notice_version: str = Field(default="local-preview-v1", min_length=1, max_length=80)
    study_notice: str = ""
    study_contact: str = ""
    study_material_retention: str = ""
    auth_mode: Literal["disabled", "firebase", "emulator"] = "disabled"
    firebase_project_id: str = ""
    firebase_allowed_uids: SecretStr = SecretStr("")
    firebase_auth_emulator_host: str = ""

    @property
    def notice_version(self):
        from app.services.financial_explanation import NOTICE, VERSION

        # Configuration changes cannot silently reuse old participant consent.
        notice = (
            NOTICE,
            VERSION,
            self.study_notice,
            self.study_contact,
            self.study_material_retention,
            self.llm_adapter,
            self.llm_provider,
            self.llm_provider_response_name,
            self.llm_provider_retention_days,
            self.llm_primary_model,
            self.push_adapter,
        )
        if self.llm_fallback_model:
            notice += (self.llm_fallback_model, "deepinfra/fp8", "DeepInfra", "ZDR")
        digest = sha256(json.dumps(notice, ensure_ascii=False).encode()).hexdigest()[:24]
        return self.study_notice_version + ":" + digest

    @field_validator("llm_primary_model", mode="before")
    @classmethod
    def planned_model(cls, value):
        # Existing local .env templates left this field empty. No alternate model.
        return value or "google/gemini-2.5-flash-lite"

    @field_validator("llm_provider_retention_days", mode="before")
    @classmethod
    def retention_from_environment(cls, value):
        if isinstance(value, str) and value in {"0", "55"}:
            return int(value)
        if type(value) is not int:
            raise ValueError("Retention must be an explicitly supported number of days")
        return value

    @model_validator(mode="after")
    def auth_configuration(self):
        if self.app_env == "participant":
            if self.auth_mode != "firebase":
                raise ValueError("Participant mode requires live Firebase authentication")
            if not all((self.study_notice, self.study_contact, self.study_material_retention)):
                raise ValueError("Participant notice, contact and research retention are required")
        if self.llm_adapter == "openrouter":
            if self.llm_provider_retention_days == 55 and (
                self.llm_provider != "google-ai-studio"
                or self.llm_provider_response_name != "Google AI Studio"
            ):
                raise ValueError("Approved retention is limited to Google AI Studio")
            required = (
                self.openrouter_api_key.get_secret_value(),
                self.llm_provider,
                self.llm_provider_response_name,
                self.llm_context_tokens,
                self.llm_input_usd_per_token,
                self.llm_output_usd_per_token,
                self.llm_privacy_reviewed,
                self.llm_rates_reviewed,
            )
            if not all(required):
                raise ValueError("Live LLM requires explicit routing and reviewed privacy/rates")
            if self.auth_mode != "firebase":
                raise ValueError("Live providers require live Firebase authentication")
            if self.llm_max_output_tokens >= self.llm_context_tokens:
                raise ValueError("Output limit must be below the reviewed model context limit")
            if self.llm_fallback_model:
                if not all(
                    (
                        self.llm_fallback_reviewed,
                        self.llm_fallback_context_tokens,
                        self.llm_fallback_input_usd_per_token,
                        self.llm_fallback_output_usd_per_token,
                    )
                ):
                    raise ValueError("Fallback requires reviewed routing/privacy/rates and context")
                if self.llm_max_output_tokens >= self.llm_fallback_context_tokens:
                    raise ValueError("Fallback output limit must be below its context limit")
        if self.push_adapter == "fcm" and self.auth_mode != "firebase":
            raise ValueError("FCM requires live Firebase configuration")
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
