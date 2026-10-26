# M5 local evidence

Updated: 2026-10-26. Scope: M5a backend persisted warning episodes only.

## Behavior and implementation

R01/R11/E01/E03 partial: migration005 adds owner-scoped warning episodes and a
partial unique index for one active episode per rule. Shared reconciliation runs
under the profile lock, inside financial writes and authenticated GET /warnings.
Ledger, assistant confirmation, schedules, coverage, occurrence resolution and
allocation changes use this transaction path. Financial receipt replay exits before
reconciliation; simulations do not invoke persistence.

CURRENT_BELOW_SAFE and FORECAST_BELOW_SAFE reuse M4 deterministic projections.
D07 CASHFLOW_DETERIORATED compares complete before/after forecasts at the identical
server timestamp, timezone, rule version, threshold and 30-day horizon. Trigger
comparison basis is persisted. Threshold-only changes do not trigger deterioration.
Refresh updates existing episodes; factual recovery resolves them; a subsequent
breach creates a new UUID. Unknown forecast/threshold retains existing episodes
marked needs_review. GET returns active episodes and review issues independently
of provider availability, push permission or preferences.

Files: backend/app/services/warnings.py, app/warning_routes.py, migrations/005_warnings.sql,
financial hooks in services/ledger.py and services/planning.py, app/main.py,
tests/test_warnings.py, tests/test_health.py and runtime OpenAPI v0.2.

## Local checks

PowerShell from backend with `$env:POSTGRES_PORT='15433'` for database commands.
Docker Desktop was initially stopped: first integration attempt failed on DB
connectivity. Restarted Desktop and ran from root:
`docker compose -p hebat up -d --wait db redis` with the same port override.
Existing volumes and the unrelated project were preserved.

- `uv run python -m app.migrate`: applied005_warnings.sql to local public schema.
- Repeated migration: none (already current).
- `uv run ruff check . --fix`: final import cleanup; zero remaining lint errors.
- `uv run ruff format --check .`:39 files already formatted.
- `uv run python -m app.export_openapi --check`: parity passes.
- `uv run pytest tests/test_warnings.py --run-integration`: four lifecycle,
  account isolation/simulation and rollback tests passed before the additional
  schedule test was added.
- Final `uv run pytest --run-integration`:82 passed,6 skipped in46.43s,
  including all five warning tests. Skips are the Auth Emulator cases; emulator
  was not started or revalidated in this slice. No warnings in the final run.
- Root `python scripts/check_prep.py --workspace`: passes37 paths, local links,
  instruction budget/fake defaults/JSON plus12 arithmetic references and10 NLP
  expectation shapes; preparation integrity only.
- Root `git diff --check`: passes.

The tests use synthetic accounts and uniquely created PostgreSQL schemas, then
remove only their own test schemas. They exercise concurrent financial receipt
retries/refresh, exact threshold equality, resolve/reopen identities, persisted
same-timestamp D07 basis, threshold-only changes, unknown coverage, authenticated
owner/project isolation, no opening anchor, read-only simulation, stale writes,
warning-persistence failure rollback and schedule-change/stop lifecycle.

## Outstanding M5 acceptance

M5 remains partial: no warning preferences/device state API or Flutter warnings
screen, no push outbox/dispatch/cooldown/quiet-hour implementation, no Celery/Beat
or daily08:00 task. No FCM/LLM call or deployment was performed. Permission-denied,
revocation while queued, stale task, uncertain acknowledgement and provider outage
notification UAT require those later components. R02/R12/R13 and full M5 are not
accepted by these backend tests. Existing live M1/M6/M7 and iOS gates remain open.

Next slice: M5b confirmed preferences/device state plus retry-safe outbox with fake
push, latest-state dispatch eligibility and cooldown/quiet-hour checks.
