from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from test_profiles import TestTokens
from test_warnings import setup

from app.core.database import database_connection
from app.core.errors import ApiError
from app.integrations.identity import Identity
from app.integrations.providers import PushReceipt
from app.main import create_app
from app.services.ledger import TransactionInput
from app.services.notifications import (
    DeviceInput,
    NotificationService,
    PreferencesInput,
    next_daytime,
)
from app.services.warnings import WarningService

CURRENT = "CURRENT_BELOW_SAFE"


class RecordingPush:
    def __init__(self, fail=False):
        self.calls = []
        self.fail = fail

    def send(self, token, event_id):
        self.calls.append((token, event_id))
        if self.fail:
            raise RuntimeError("synthetic provider outage with private token")
        return PushReceipt(simulated=True, delivered=False)


@pytest.mark.parametrize(
    "stamp,expected",
    [
        ("2026-10-26T00:59:59+00:00", "2026-10-26T01:00:00+00:00"),
        ("2026-10-26T01:00:00+00:00", "2026-10-26T01:00:00+00:00"),
        ("2026-10-26T13:59:59+00:00", "2026-10-26T13:59:59+00:00"),
        ("2026-10-26T14:00:00+00:00", "2026-10-27T01:00:00+00:00"),
    ],
)
def test_wib_quiet_hours(stamp, expected):
    assert next_daytime(datetime.fromisoformat(stamp)) == datetime.fromisoformat(expected)


def rows(settings):
    with database_connection(settings) as c:
        return c.execute(
            "SELECT id,state,financial_revision,attempted_at FROM push_outbox "
            "ORDER BY available_at,id"
        ).fetchall()


def configure(settings, permission="permitted"):
    owner, ledger, now = setup(settings)
    service = NotificationService(settings)
    service.set_preferences(
        owner,
        "preferences",
        PreferencesInput(
            expected_preferences_revision=0, push_enabled=True, enabled_types=[CURRENT]
        ),
    )
    did = uuid4()
    service.set_device(
        owner,
        did,
        "device",
        DeviceInput(
            expected_device_revision=0,
            permission=permission,
            token="synthetic-token" if permission == "permitted" else None,
        ),
    )
    return owner, ledger, now, service, did


def breach(owner, ledger, now, revision=3, key="breach"):
    return ledger.write(
        owner,
        key,
        "create",
        TransactionInput(
            expected_revision=revision,
            amount="150.00",
            kind="expense",
            occurred_at=now - timedelta(seconds=1),
        ),
    )


@pytest.mark.integration
@pytest.mark.parametrize("permission", ["unknown", "denied", "revoked"])
def test_push_off_never_blocks_warning_or_ledger_and_no_retroactive_push(
    account_database, permission
):
    owner, ledger, now, service, did = configure(account_database, permission)
    breach(owner, ledger, now)
    assert len(WarningService(account_database).refresh(owner).items) == 3
    assert rows(account_database) == []
    service.set_device(
        owner,
        did,
        "allow",
        DeviceInput(expected_device_revision=1, permission="permitted", token="synthetic-token"),
    )
    WarningService(account_database).refresh(owner)
    assert rows(account_database) == []


@pytest.mark.integration
@pytest.mark.parametrize("change", ["revoke", "disable", "types", "recovery"])
def test_queued_work_rechecks_latest_eligibility(account_database, change):
    owner, ledger, now, service, did = configure(account_database)
    breach(owner, ledger, now)
    event = rows(account_database)[0][0]
    if change == "revoke":
        service.set_device(
            owner, did, "revoke", DeviceInput(expected_device_revision=1, permission="revoked")
        )
    elif change in ("disable", "types"):
        service.set_preferences(
            owner,
            "disable",
            PreferencesInput(
                expected_preferences_revision=1,
                push_enabled=change == "types",
                enabled_types=[] if change == "types" else [CURRENT],
            ),
        )
    else:
        ledger.write(
            owner,
            "recovery",
            "create",
            TransactionInput(expected_revision=4, amount="150.00", kind="income", occurred_at=now),
        )
    adapter = RecordingPush()
    assert (
        service.dispatch(owner, event, adapter, next_daytime(now) + timedelta(seconds=2))
        == "skipped"
    )
    assert not adapter.calls
    assert rows(account_database)[0][1] == "cancelled"
    assert ledger.setup(owner).financial_revision == (5 if change == "recovery" else 4)


@pytest.mark.integration
@pytest.mark.parametrize("fail", [False, True])
def test_concurrent_claim_uncertain_ack_and_rolling_cooldown(account_database, fail):
    owner, ledger, now, service, _ = configure(account_database)
    breach(owner, ledger, now)
    event = rows(account_database)[0][0]
    when = next_daytime(now) + timedelta(seconds=2)
    adapter = RecordingPush(fail)
    with ThreadPoolExecutor(max_workers=4) as pool:
        outcomes = list(pool.map(lambda _: service.dispatch(owner, event, adapter, when), range(4)))
    assert len(adapter.calls) == 1
    assert outcomes.count("uncertain" if fail else "simulated") == 1
    assert service.dispatch(owner, event, adapter, when + timedelta(days=2)) == "skipped"
    ledger.write(
        owner,
        "recover",
        "create",
        TransactionInput(expected_revision=4, amount="150.00", kind="income", occurred_at=now),
    )
    breach(owner, ledger, now, 5, "reopen")
    new_event = next(r[0] for r in rows(account_database) if r[0] != event)
    assert service.dispatch(owner, new_event, adapter, when + timedelta(hours=1)) == "skipped"
    assert len(adapter.calls) == 1
    service.dispatch(owner, new_event, adapter, next_daytime(when + timedelta(hours=24)))
    assert len(adapter.calls) == 2
    assert adapter.calls[0] == ("synthetic-token", str(event))  # opaque payload only


@pytest.mark.integration
def test_revocation_between_reservation_and_send_and_deleted_owner(account_database, monkeypatch):
    owner, ledger, now, service, did = configure(account_database)
    breach(owner, ledger, now)
    event = rows(account_database)[0][0]
    run = service.run_existing
    calls = 0

    def interrupt(identity, action):
        nonlocal calls
        calls += 1
        if calls == 2:
            service.set_device(
                owner,
                did,
                "late-revoke",
                DeviceInput(expected_device_revision=1, permission="revoked"),
            )
        return run(identity, action)

    monkeypatch.setattr(service, "run_existing", interrupt)
    adapter = RecordingPush()
    assert (
        service.dispatch(owner, event, adapter, next_daytime(now) + timedelta(seconds=2))
        == "cancelled"
    )
    assert adapter.calls == []
    missing = Identity("demo-hebat", "deleted-synthetic")
    assert service.dispatch(missing, event, adapter) == "skipped"
    with database_connection(account_database) as c:
        assert (
            c.execute(
                "SELECT 1 FROM account_profiles WHERE owner_uid=%s", (missing.uid,)
            ).fetchone()
            is None
        )


@pytest.mark.integration
def test_device_receipt_replay_is_current_owner_only_and_token_is_private(account_database):
    owner, ledger, _, service, did = configure(account_database)
    service.set_device(
        owner, did, "revoke", DeviceInput(expected_device_revision=1, permission="revoked")
    )
    replay = service.set_device(
        owner,
        did,
        "device",
        DeviceInput(expected_device_revision=0, permission="permitted", token="synthetic-token"),
    )
    assert replay.permission == "revoked" and replay.device_revision == 2
    assert service.get_preferences(owner).financial_revision == 3
    assert ledger.setup(owner).onboarding_complete
    other = Identity("demo-hebat", "synthetic-b")
    app = create_app(account_database, verifier=TestTokens())
    with TestClient(app) as client:
        a = {"Authorization": "Bearer synthetic-a"}
        b = {"Authorization": "Bearer synthetic-b"}
        assert client.get("/api/v1/warning-preferences").status_code == 401
        assert client.get("/api/v1/push-devices/" + str(did), headers=b).status_code == 404
        response = client.get("/api/v1/push-devices/" + str(did), headers=a)
        assert response.status_code == 200 and "token" not in response.text
        assert response.headers["cache-control"] == "no-store"
        response = client.put(
            "/api/v1/push-devices/" + str(uuid4()),
            headers={**a, "Idempotency-Key": "invalid"},
            json={
                "expected_device_revision": 0,
                "permission": "denied",
                "token": "private-bad-token",
            },
        )
        assert response.status_code == 422 and "private-bad-token" not in response.text
    # Released token may be explicitly bound to another account, never silently transferred.
    service.set_device(
        other,
        uuid4(),
        "other-device",
        DeviceInput(expected_device_revision=0, permission="permitted", token="synthetic-token"),
    )
    with pytest.raises(ApiError) as error:
        service.set_device(
            owner,
            did,
            "take-back",
            DeviceInput(
                expected_device_revision=2, permission="permitted", token="synthetic-token"
            ),
        )
    assert error.value.code == "DEVICE_IN_USE"
    with database_connection(account_database) as c:
        assert "synthetic-token" not in str(
            c.execute("SELECT result FROM financial_receipts").fetchall()
        )


@pytest.mark.integration
def test_permitted_without_transport_token_and_stale_revision_dispatch(account_database):
    owner, ledger, now, service, did = configure(account_database, "unknown")
    service.set_device(
        owner,
        did,
        "permission-only",
        DeviceInput(expected_device_revision=1, permission="permitted"),
    )
    breach(owner, ledger, now)
    assert rows(account_database) == []
    # Enabling a transport later does not backfill the existing episode.
    service.set_device(
        owner,
        did,
        "token-later",
        DeviceInput(expected_device_revision=2, permission="permitted", token="synthetic-token"),
    )
    ledger.write(
        owner,
        "recover",
        "create",
        TransactionInput(expected_revision=4, amount="150.00", kind="income", occurred_at=now),
    )
    breach(owner, ledger, now, 5, "new-breach")
    event = rows(account_database)[0][0]
    ledger.write(
        owner,
        "later-edit",
        "create",
        TransactionInput(expected_revision=6, amount="1.00", kind="income", occurred_at=now),
    )
    adapter = RecordingPush()
    assert (
        service.dispatch(owner, event, adapter, next_daytime(now) + timedelta(seconds=2))
        == "simulated"
    )
    assert rows(account_database)[0][2] == 7
