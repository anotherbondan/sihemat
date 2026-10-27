# M5 warning persistence evidence — 27 October 2026

## Implemented in this slice

- Migration 005 adds owner-scoped warning preferences, stable warning episodes,
  and a retry-safe notification outbox.
- `GET /api/v1/warnings` exposes active in-app warnings independently of push.
- `PATCH /api/v1/warning-preferences` updates enabled warning types and fake-push
  opt-in with expected-revision and durable idempotency-key semantics.
- Current-balance and complete 30-day forecast predicates are evaluated by the
  existing deterministic planning domain and persisted after confirmed ledger or
  schedule changes. Recovery resolves active episodes and cancels pending outbox.
- Push is still fake and no real worker/FCM dispatch or device-permission endpoint
  is claimed in this slice.

## Checks

| Command | Result |
| --- | --- |
| `uv run ruff check app tests` | PASS |
| `uv run pytest -q tests/test_health.py tests/test_settings_providers.py` | 18 passed |
| `uv run pytest --run-integration -q tests/test_ledger.py tests/test_planning.py tests/test_profiles.py` | BLOCKED: local test settings have no database credential; no integration result claimed |

## Remaining M5 work

Implement worker/outbox claiming and fake push delivery, device permission state,
quiet-hours and rolling-24-hour cooldown rechecks, persisted D07 deterioration
comparison basis, Flutter warnings/preferences screens, and failure/ownership
integration tests against PostgreSQL.
