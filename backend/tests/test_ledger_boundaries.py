from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient
from test_profiles import TestTokens

from app.core.errors import ApiError
from app.integrations.identity import Identity
from app.main import create_app
from app.services.ledger import LedgerService, OpeningInput, TransactionInput

pytestmark = pytest.mark.integration


def test_stable_cursor_filters_and_required_headers(account_database):
    with TestClient(create_app(account_database, verifier=TestTokens())) as client:
        h = {"Authorization": "Bearer synthetic-a", "Idempotency-Key": "anchor"}
        assert (
            client.put(
                "/api/v1/onboarding",
                headers=h,
                json={
                    "expected_revision": 0,
                    "opening_balance": "-1.00",
                    "opening_at": "2026-01-01T00:00:00Z",
                    "safe_balance": "0.00",
                },
            ).status_code
            == 200
        )
        for i in range(3):
            h["Idempotency-Key"] = f"transaction-{i}"
            response = client.post(
                "/api/v1/transactions",
                headers=h,
                json={
                    "expected_revision": i + 1,
                    "amount": "999999999999999999.99",
                    "kind": "income",
                    "occurred_at": "2026-01-02T07:00:00+07:00",
                    "category": "food" if i < 2 else "transport",
                },
            )
            assert response.status_code == 200, response.text
        first = client.get("/api/v1/transactions?limit=2", headers=h).json()
        second = client.get(
            "/api/v1/transactions", params={"limit": 2, "cursor": first["next_cursor"]}, headers=h
        ).json()
        ids = [r["id"] for r in first["items"] + second["items"]]
        assert len(set(ids)) == 3 and ids == sorted(ids, reverse=True)
        assert second["next_cursor"] is None
        filtered = client.get(
            "/api/v1/transactions",
            headers=h,
            params={
                "category": "food",
                "start": "2026-01-02T00:00:00Z",
                "end": "2026-01-02T00:00:00Z",
            },
        ).json()
        assert len(filtered["items"]) == 2
        assert client.get("/api/v1/transactions?cursor=invalid", headers=h).status_code == 422
        assert (
            client.post(
                "/api/v1/transactions", headers={"Authorization": h["Authorization"]}, json={}
            ).status_code
            == 422
        )
        current = client.get("/api/v1/dashboard", headers=h).json()
        assert current["recorded_balance"] == "2999999999999999998.97"
        h["Idempotency-Key"] = "anchor-unconfirmed"
        assert (
            client.put(
                "/api/v1/onboarding",
                headers=h,
                json={
                    "expected_revision": 4,
                    "opening_balance": "2.00",
                    "opening_at": "2026-01-01T00:00:00Z",
                },
            ).status_code
            == 422
        )


def test_competing_writes_and_cross_project_mutations(account_database):
    service = LedgerService(account_database)
    owner = Identity("project-a", "same-uid")
    other = Identity("project-b", "same-uid")
    anchor = OpeningInput(
        expected_revision=0, opening_balance="0.00", opening_at=datetime(2026, 1, 1, tzinfo=UTC)
    )
    for identity in (owner, other):
        service.write(identity, "anchor", "onboarding", anchor)
    body = TransactionInput(
        expected_revision=1,
        amount="1.00",
        kind="income",
        occurred_at=datetime(2026, 1, 2, tzinfo=UTC),
    )

    def write(key):
        try:
            return service.write(owner, key, "create", body)
        except ApiError as error:
            assert error.code == "REVISION_STALE"
            return None

    with ThreadPoolExecutor(max_workers=2) as executor:
        results = list(executor.map(write, ["one", "two"]))
    assert sum(r is not None for r in results) == 1
    tx = next(r.transaction for r in results if r is not None)
    for operation in (f"update:{tx.id}", f"delete:{tx.id}"):
        with pytest.raises(ApiError) as error:
            service.write(
                other,
                operation.replace(":", "_"),
                operation,
                {"expected_revision": 1} if operation.startswith("delete") else body,
                tx.id,
            )
        assert error.value.status == 404
    assert service.setup(other).financial_revision == 1
    assert service.list(other).items == []
