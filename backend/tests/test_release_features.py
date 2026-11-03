import json
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.core.database import database_connection
from app.core.errors import ApiError
from app.core.settings import Settings
from app.integrations.cost_guard import BudgetError
from app.integrations.durable_budget import DurableBudget, owner_hash
from app.integrations.identity import Identity
from app.integrations.live_providers import OpenRouterLlm, ProviderUnavailable, encode_json
from app.integrations.providers import FakeLlm
from app.main import create_app
from app.services.accounts import AccountService
from app.services.profiles import ProfileService


def configured(**overrides):
    values = dict(
        _env_file=None,
        auth_mode="firebase",
        firebase_project_id="synthetic-project",
        firebase_allowed_uids="synthetic-a",
        firebase_auth_emulator_host="",
        llm_adapter="openrouter",
        openrouter_api_key="synthetic-private-key",
        llm_provider="synthetic-provider",
        llm_provider_response_name="Synthetic Provider",
        llm_budget_usd="5",
        llm_owner_daily_usd="0.1",
        llm_request_cap_usd="0.01",
        llm_context_tokens=10000,
        llm_input_usd_per_token="0.0000001",
        llm_output_usd_per_token="0.0000004",
        llm_privacy_reviewed=True,
        llm_rates_reviewed=True,
    )
    return Settings(**(values | overrides))


@pytest.mark.parametrize(
    "field,value",
    [
        ("llm_privacy_reviewed", False),
        ("llm_rates_reviewed", False),
        ("llm_provider", ""),
        ("llm_primary_model", "alternate-model"),
    ],
)
def test_live_configuration_is_explicit_and_fail_closed(field, value):
    with pytest.raises(ValidationError):
        configured(**{field: value})


def test_live_configuration_does_not_require_or_enforce_legacy_budget_caps():
    settings = configured(llm_budget_usd=None, llm_owner_daily_usd=None, llm_request_cap_usd=None)
    assert settings.llm_adapter == "openrouter"
    assert configured(llm_budget_usd="6", llm_request_cap_usd="0.0001")


def test_participant_mode_requires_real_auth_notice_contact_and_retention():
    with pytest.raises(ValidationError):
        Settings(_env_file=None, app_env="participant")
    assert (
        configured(
            app_env="participant",
            study_notice="Synthetic notice",
            study_contact="synthetic-contact",
            study_material_retention="Synthetic date",
        ).app_env
        == "participant"
    )


class BudgetStub:
    def __init__(self):
        self.reservations = []
        self.settlements = []

    def reserve(self, owner, maximum):
        self.reservations.append((owner, maximum))
        return "synthetic-attempt"

    def settle(self, attempt, actual):
        self.settlements.append((attempt, actual))


def test_live_adapter_pins_route_minimizes_context_and_preserves_exact_cost():
    budget = BudgetStub()
    calls = []
    draft = FakeLlm().propose("unknown")

    def transport(key, payload, timeout):
        calls.append(payload)
        assert key == "synthetic-private-key"
        return {
            "model": "google/gemini-2.5-flash-lite",
            "provider": "Synthetic Provider",
            "usage": {"cost": Decimal("0.000123456789"), "total_tokens": 50},
            "choices": [{"finish_reason": "stop", "message": {"content": json.dumps(draft)}}],
        }

    result = OpenRouterLlm(configured(), budget, transport).propose(
        "unknown",
        {
            "budget_owner": "opaque-owner",
            "reference_on": "2026-11-02",
            "raw_history": "never-forward",
        },
    )
    assert result == draft
    assert len(calls) == 1
    assert calls[0]["provider"]["allow_fallbacks"] is False
    assert calls[0]["provider"]["only"] == ["synthetic-provider"]
    assert "max_price" not in calls[0]["provider"]
    assert calls[0]["provider"]["data_collection"] == "deny"
    assert calls[0]["provider"]["zdr"] is True
    assert "opaque-owner" not in encode_json(calls[0])
    assert "never-forward" not in encode_json(calls[0])
    assert budget.settlements == [("synthetic-attempt", Decimal("0.000123456789"))]
    assert result.metadata["cost_usd"] == "0.000123456789"


def test_retention_opt_in_is_provider_specific_and_invalidates_previous_consent():
    previous = configured()
    with pytest.raises(ValidationError):
        configured(llm_provider_retention_days=55)
    with pytest.raises(ValidationError):
        configured(llm_provider_retention_days=30)
    approved = configured(
        llm_provider="google-ai-studio",
        llm_provider_response_name="Google AI Studio",
        llm_provider_retention_days=55,
    )
    zero_retention = configured(
        llm_provider="google-ai-studio", llm_provider_response_name="Google AI Studio"
    )
    assert approved.notice_version != zero_retention.notice_version != previous.notice_version
    calls = []

    def transport(key, payload, timeout):
        calls.append(payload)
        return {
            "model": approved.llm_primary_model,
            "provider": "Google AI Studio",
            "usage": {"cost": Decimal("0.0001")},
            "choices": [
                {
                    "finish_reason": "stop",
                    "message": {"content": json.dumps(FakeLlm().propose("unknown"))},
                }
            ],
        }

    OpenRouterLlm(approved, BudgetStub(), transport).propose("unknown", {"budget_owner": "owner"})
    assert calls[0]["provider"]["only"] == ["google-ai-studio"]
    assert calls[0]["provider"]["allow_fallbacks"] is False
    assert calls[0]["provider"]["zdr"] is False
    assert calls[0]["provider"]["data_collection"] == "allow"


def test_retention_runtime_environment_and_unsupported_policy_fail_closed(monkeypatch):
    route = {"llm_provider": "google-ai-studio", "llm_provider_response_name": "Google AI Studio"}
    monkeypatch.setenv("LLM_PROVIDER_RETENTION_DAYS", "55")
    assert configured(**route).llm_provider_retention_days == 55
    monkeypatch.setenv("LLM_PROVIDER_RETENTION_DAYS", "0")
    assert configured(**route).llm_provider_retention_days == 0
    monkeypatch.setenv("LLM_PROVIDER_RETENTION_DAYS", "30")
    with pytest.raises(ValidationError):
        configured(**route)


@pytest.mark.parametrize("outcome", ["timeout", "missing_usage", "wrong_provider", "malformed"])
def test_live_failure_never_retries_or_releases_uncertain_cost(outcome):
    budget = BudgetStub()
    calls = []

    def transport(*args):
        calls.append(True)
        if outcome == "timeout":
            raise TimeoutError("private provider payload")
        return {
            "model": "google/gemini-2.5-flash-lite",
            "provider": "other" if outcome == "wrong_provider" else "Synthetic Provider",
            "usage": {} if outcome == "missing_usage" else {"cost": Decimal("0.001")},
            "choices": [{"finish_reason": "stop", "message": {"content": "{}"}}],
        }

    with pytest.raises(ProviderUnavailable, match="Draft provider unavailable") as error:
        OpenRouterLlm(configured(), budget, transport).propose("unknown", {"budget_owner": "owner"})
    assert "private" not in str(error.value)
    assert len(calls) == len(budget.reservations) == 1


@pytest.mark.integration
def test_usage_accounting_never_blocks_on_caps_disabled_state_or_overage(account_database):
    settings = account_database.model_copy(
        update={
            "llm_budget_usd": Decimal("0.05"),
            "llm_owner_daily_usd": Decimal("0.05"),
            "llm_request_cap_usd": Decimal("0.01"),
        }
    )

    with database_connection(settings) as c:
        c.execute("UPDATE provider_budget SET disabled=TRUE,retired_spend=100")

    def reserve(_):
        return DurableBudget(settings).reserve("owner", Decimal("0.02"))

    with ThreadPoolExecutor(max_workers=8) as pool:
        attempts = [value for value in pool.map(reserve, range(12)) if value]
    assert len(attempts) == 12
    guard = DurableBudget(settings)
    assert Decimal(guard.snapshot()["reserved_usd"]) == Decimal("0.24")
    assert guard.snapshot()["budget_blocking"] is False
    guard.settle(attempts[0], Decimal("0.001"))
    guard.settle(attempts[0], Decimal("0.001"))
    with pytest.raises(BudgetError):
        guard.settle(attempts[0], Decimal("0.002"))
    with database_connection(settings) as c:
        c.execute(
            "UPDATE provider_reservations SET "
            "expires_at=CURRENT_TIMESTAMP-INTERVAL '1 minute' "
            "WHERE actual IS NULL"
        )
    DurableBudget(settings).reserve("owner", Decimal("0.01"))
    assert Decimal(guard.snapshot()["reserved_usd"]) == Decimal("0.23")
    guard.settle(attempts[1], Decimal("0.03"))
    assert Decimal(guard.snapshot()["spent_usd"]) == Decimal("100.031")
    DurableBudget(settings).reserve("another-owner", Decimal("0.001"))

    # Exercise the real adapter and DB recorder after accumulated uncertain bills.
    settings = settings.model_copy(
        update={
            "llm_context_tokens": 10000,
            "llm_input_usd_per_token": Decimal("0.0000001"),
            "llm_output_usd_per_token": Decimal("0.0000004"),
            "llm_provider_response_name": "Synthetic Provider",
        }
    )
    draft = FakeLlm().propose("unknown")
    calls = []

    def transport(*args):
        calls.append(True)
        return {
            "model": settings.llm_primary_model,
            "provider": "Synthetic Provider",
            "usage": {"cost": Decimal("0.1")},
            "choices": [{"finish_reason": "stop", "message": {"content": json.dumps(draft)}}],
        }

    assert (
        OpenRouterLlm(settings, transport=transport).propose("unknown", {"budget_owner": "owner"})
        == draft
    )
    assert len(calls) == 1
    with database_connection(settings) as c:
        c.execute("INSERT INTO account_deletions(owner_hash) VALUES ('deleted-owner')")
    with pytest.raises(BudgetError, match="Account deleted"):
        guard.reserve("deleted-owner", Decimal("0.001"))


class Tokens:
    def verify(self, token):
        return Identity("synthetic-project", token)

    def close(self):
        pass


class DeleteStub:
    removed = False

    def delete(self, project, uid):
        return self.removed


@pytest.mark.integration
def test_consent_versions_and_delete_are_owner_scoped_and_prevent_bootstrap(account_database):
    settings = account_database
    a, b = Identity("synthetic-project", "a"), Identity("synthetic-project", "b")
    profiles = ProfileService(settings)
    profiles.get(a)
    profiles.get(b)
    accounts = AccountService(settings)
    assert accounts.notice(a)["accepted"] is False
    with pytest.raises(ApiError) as error:
        accounts.accept(a, "outdated-notice")
    assert error.value.status == 409
    accounts.accept(a, settings.notice_version)
    assert accounts.notice(a)["accepted"] is True
    assert accounts.notice(b)["accepted"] is False
    participant = settings.model_copy(update={"app_env": "participant"})
    AccountService(participant).require_consent(a)
    with pytest.raises(ApiError) as error:
        AccountService(participant).require_consent(b)
    assert error.value.status == 403
    deletion = DeleteStub()
    assert accounts.delete(a, deletion) == {"deleted": True, "identity_cleanup_pending": True}
    with pytest.raises(ApiError) as error:
        profiles.get(a)
    assert error.value.status == 410
    deletion.removed = True
    assert accounts.delete(a, deletion)["identity_cleanup_pending"] is False
    assert profiles.get(b).timezone == "Asia/Jakarta"
    with database_connection(settings) as c:
        assert c.execute(
            "SELECT identity_uid FROM account_deletions WHERE owner_hash=%s",
            (owner_hash(a.project_id, a.uid),),
        ).fetchone() == (None,)
        assert c.execute("SELECT count(*) FROM participant_consents").fetchone() == (0,)


@pytest.mark.integration
def test_account_api_requires_confirmation_and_cannot_select_another_owner(account_database):
    ProfileService(account_database).get(Identity("synthetic-project", "a"))
    ProfileService(account_database).get(Identity("synthetic-project", "b"))
    with TestClient(create_app(account_database, verifier=Tokens())) as client:
        headers = {"Authorization": "Bearer a"}
        assert client.delete("/api/v1/account", headers=headers).status_code == 422
        response = client.delete("/api/v1/account?confirm=true&user_id=b", headers=headers)
        assert response.status_code == 200
        assert response.json()["deleted"] is True
        assert client.get("/api/v1/profile", headers=headers).status_code == 410
        assert (
            client.get("/api/v1/profile", headers={"Authorization": "Bearer b"}).status_code == 200
        )


@pytest.mark.integration
def test_purge_covers_financial_chat_schedules_devices_jobs_and_restore(account_database):
    from test_assistant import extract, review
    from test_notifications import breach, configure

    from app.integrations.providers import FakePush
    from app.maintenance import reapply_deletions
    from app.services.accounts import OWNED_TABLES
    from app.services.assistant import AssistantService
    from app.services.assistant_models import DraftConfirmInput
    from app.services.ledger import TransactionInput
    from app.services.planning import PlanningService
    from app.services.planning_domain import Allocation, ScheduleInput
    from app.services.warning_jobs import run_owner

    owner, ledger, now, _, _ = configure(account_database)
    breach(owner, ledger, now)
    other = Identity("demo-hebat", "unaffected-b")
    ProfileService(account_database).get(other)
    assistant = AssistantService(account_database, FakeLlm())
    output = extract(assistant, owner, revision=4)
    draft = review(assistant, owner, output.drafts[0], revision=4)
    assistant.confirm(
        owner,
        "draft-confirm",
        draft.id,
        DraftConfirmInput(expected_revision=4, expected_draft_version=draft.draft_version),
    )
    tomorrow = (now + timedelta(days=1)).date()
    schedule = PlanningService(account_database).mutate(
        owner,
        "schedule-create",
        "schedule:create",
        ScheduleInput(
            expected_revision=5,
            kind="expense",
            amount="50.00",
            first_on=tomorrow,
            repeat="monthly",
            source="Synthetic rent",
        ),
    )
    ledger.write(
        owner,
        "allocated",
        "create",
        TransactionInput(
            expected_revision=6,
            amount="10.00",
            kind="expense",
            occurred_at=now,
            allocations=[
                Allocation(schedule_id=schedule.schedule.id, occurrence_on=tomorrow, amount="10.00")
            ],
        ),
    )
    with database_connection(account_database) as c:
        c.execute(
            "INSERT INTO "
            "occurrence_resolutions(schedule_id,occurrence_on,due_on,reason)"
            " VALUES (%s,%s,%s,'Synthetic review')",
            (schedule.schedule.id, tomorrow, tomorrow),
        )
    deletion = DeleteStub()
    deletion.removed = True
    AccountService(account_database).delete(owner, deletion)
    with database_connection(account_database) as c:
        for table in (*OWNED_TABLES, "ledger_transactions", "confirmed_schedules"):
            from psycopg import sql

            assert c.execute(
                sql.SQL(
                    "SELECT count(*) FROM {} WHERE firebase_project_id=%s AND owner_uid=%s"
                ).format(sql.Identifier(table)),
                (owner.project_id, owner.uid),
            ).fetchone() == (0,)
        for table in ("occurrence_allocations", "occurrence_resolutions", "schedule_versions"):
            assert c.execute(
                sql.SQL("SELECT count(*) FROM {}").format(sql.Identifier(table))
            ).fetchone() == (0,)
        # A restored old profile must be hidden and purged before traffic/jobs resume.
        c.execute(
            "INSERT INTO "
            "account_profiles(firebase_project_id,owner_uid,timezone)"
            " VALUES (%s,%s,'Asia/Jakarta')",
            (owner.project_id, owner.uid),
        )
    assert run_owner(account_database, owner.project_id, owner.uid, FakePush()) == 0
    assert reapply_deletions(account_database) == {"mode": "dry_run", "accounts": 1}
    assert reapply_deletions(account_database, apply=True)["accounts"] == 1
    assert ProfileService(account_database).get(other).timezone == "Asia/Jakarta"


@pytest.mark.integration
def test_study_purge_keeps_usage_accounting_and_is_project_scoped(account_database):
    from app.services.accounts import purge_due_study

    settings = account_database.model_copy(
        update={
            "firebase_project_id": "study-a",
            "llm_budget_usd": Decimal("0.01"),
            "llm_owner_daily_usd": Decimal("0.01"),
            "llm_request_cap_usd": Decimal("0.01"),
        }
    )
    a, b = Identity("study-a", "same-uid"), Identity("study-b", "same-uid")
    ProfileService(settings).get(a)
    ProfileService(settings).get(b)
    guard = DurableBudget(settings)
    guard.reserve(owner_hash(a.project_id, a.uid), Decimal("0.01"))
    assert purge_due_study(settings) == 0
    with database_connection(settings) as c:
        c.execute(
            "INSERT INTO study_lifecycle VALUES (%s,%s,%s)",
            (
                "study-a",
                datetime.now(UTC) - timedelta(days=30),
                datetime.now(UTC) - timedelta(days=1),
            ),
        )
    assert purge_due_study(settings) == 1
    assert Decimal(guard.snapshot()["spent_usd"]) == Decimal("0.01")
    assert Decimal(guard.snapshot()["reserved_usd"]) == 0
    guard.reserve("another-owner", Decimal("0.001"))
    assert ProfileService(settings).get(b).timezone == "Asia/Jakarta"


@pytest.mark.integration
def test_notice_content_change_requires_fresh_consent(account_database):
    owner = Identity("synthetic", "notice-owner")
    AccountService(account_database).accept(owner, account_database.notice_version)
    changed = account_database.model_copy(
        update={"app_env": "participant", "study_notice": "Changed provider disclosure"}
    )
    with pytest.raises(ApiError) as error:
        AccountService(changed).require_consent(owner)
    assert error.value.status == 403


def test_fcm_uses_one_generic_data_only_http_attempt(monkeypatch):
    from app.integrations.live_providers import FcmPush

    calls = []

    class Response:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def read(self, limit):
            return b'{"name":"projects/synthetic/messages/accepted"}'

    class Opener:
        def open(self, request, timeout):
            calls.append((request, timeout))
            return Response()

    monkeypatch.setattr("app.integrations.live_providers.build_opener", lambda *args: Opener())
    adapter = FcmPush(Settings(_env_file=None))
    adapter._access_token = "synthetic-oauth"
    assert adapter.send("synthetic-device", "synthetic-event").delivered
    request, timeout = calls[0]
    payload = json.loads(request.data)
    assert payload["message"]["data"] == {"event_id": "synthetic-event"}
    assert set(payload["message"]) == {"token", "data", "android"}
    assert len(calls) == 1 and timeout == 2


@pytest.mark.integration
def test_failed_push_preparation_does_not_resend_or_block_in_app_warning(account_database):
    from test_notifications import breach, configure, rows

    from app.services.warnings import WarningService

    owner, ledger, now, service, _ = configure(account_database)
    breach(owner, ledger, now)
    event = rows(account_database)[0][0]

    class Unavailable:
        def prepare(self):
            raise TimeoutError("private credential detail")

        def send(self, *args):
            pytest.fail("No dispatch after failed credential preparation")

    daytime = (now + timedelta(days=2)).replace(hour=1, minute=0, second=0)
    assert service.dispatch(owner, event, Unavailable(), now=daytime) == "uncertain"
    assert service.dispatch(owner, event, Unavailable(), now=daytime) == "skipped"
    assert WarningService(account_database).refresh(owner).items


@pytest.mark.integration
def test_logout_without_new_consent_revokes_delivery_only_and_is_owner_scoped(account_database):
    from test_notifications import breach, configure

    from app.services.notifications import DeviceInput, NotificationService

    owner, ledger, now, _, _ = configure(account_database)
    breach(owner, ledger, now)
    other = Identity(owner.project_id, "unaffected-b")
    NotificationService(account_database).set_device(
        other,
        uuid4(),
        "other-device",
        DeviceInput(
            expected_device_revision=0, permission="permitted", token="synthetic-other-token"
        ),
    )
    participant = account_database.model_copy(update={"app_env": "participant"})
    accounts = AccountService(participant)
    with pytest.raises(ApiError) as error:
        accounts.require_consent(owner)
    assert error.value.status == 403
    assert accounts.logout(owner) == {"revoked": True}
    assert accounts.logout(owner) == {"revoked": True}
    with database_connection(account_database) as c:
        assert c.execute(
            "SELECT token,permission FROM push_devices WHERE "
            "firebase_project_id=%s AND owner_uid=%s",
            (owner.project_id, owner.uid),
        ).fetchone() == (None, "revoked")
        assert c.execute(
            "SELECT permission FROM push_devices WHERE firebase_project_id=%s AND owner_uid=%s",
            (other.project_id, other.uid),
        ).fetchone() == ("permitted",)
        assert c.execute(
            "SELECT financial_revision FROM account_profiles "
            "WHERE firebase_project_id=%s AND owner_uid=%s",
            (owner.project_id, owner.uid),
        ).fetchone() == (4,)
        assert c.execute("SELECT count(*) FROM ledger_transactions").fetchone() == (1,)
