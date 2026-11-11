> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M5 local evidence

Updated: 2026-10-26. Scope: M5a episodes plus M5b local fake notification lifecycle.
M5b evidence uses the working tree based on b4f54c2, not a new committed revision.
Host: Windows, Python3.13.7, Flutter3.35.7/Dart3.9.2, JDK21 and the existing isolated
HEBAT_M0_API_36_1 AVD. Existing PostgreSQL/Redis volumes and user AVD are preserved.

## M5b behavior and evidence

Migration006 adds confirmed push preferences, owner-scoped device state, durable
outbox and daily reconciliation markers. Push defaults off; missing or denied OS
permission never blocks financial writes or in-app warnings. Only a new eligible
episode enqueues. Type preferences control interruption, not risk computation.
Preference/device revisions are independent of financial_revision. Setup and profile
read the actual confirmed onboarding fields; an explicit push-off choice counts.

Dispatch rechecks fresh financial state, permission/token and preferences, applies
WIB quiet hours and rolling24h/type cooldown across devices, and atomically reserves
the attempt before transport work. Recovery cancels pending work. Concurrent tasks
cannot send the same event twice. Unknown acknowledgement/crash consumes cooldown;
claimed/uncertain events are deliberately not auto-resent. A second owner lock
serializes server-side revocation with the provider call. Only opaque event ID and
target token enter the adapter; raw token/provider exception is never in receipts,
HTTP responses or technical logs. Fake receipt is simulated, not delivered.

One Beat60s entry calls shared services: due outbox each tick and once-daily08:00 WIB
reconciliation, with catch-up after downtime. Jobs use existing owner identities
and never bootstrap a deleted owner. API refresh does not depend on Redis/worker.

Flutter adds Peringatan, current/forecast warning detail and review/confirm for push
preferences, with same-key uncertain retry. Native notification permission is queried
on authenticated startup/resume; the request is a separate visible button. Device
state sync is serialized; logout revokes its session binding. Native gateway supplies
no FCM token, so local permission-only records are never dispatch eligible.

Latest backend commands, from backend with POSTGRES_PORT=15433:

| Command | Result |
| --- | --- |
| uv sync --frozen | Pass,73 packages checked |
| uv run ruff check . | Pass |
| uv run ruff format --check . |44 files formatted |
| uv run python -m app.migrate |006_notifications.sql applied; repeat no-op |
| uv run python -m app.export_openapi --check | Pass |
| uv run pytest --run-integration --run-auth-emulator |106 passed,76.34s; real PostgreSQL/Redis/Auth Emulator |
| uv run pytest tests/test_notifications.py tests/test_warning_jobs.py --run-integration |18 passed,32.74s |

The new checks cover quiet-hour boundaries, initially unknown/denied/revoked,
permission without token, no retroactive opt-in, preference/type changes while
queued, recovery, concurrent dispatch, outage/uncertain acknowledgement, cooldown
across reopened episodes, late revocation between claim/send, token privacy and
cross-account binding, stale financial revision rebasing, missing/deleted owners,
daily duplicate jobs and a real Celery solo worker receiving a task through Redis.

Flutter `flutter test`:43 passed. `flutter analyze`: no issues after brace fixes.
Native Android compile: from mobile/android with JAVA_HOME=JDK21,
`./gradlew.bat app:assembleDebug --offline --console=plain`: BUILD SUCCESSFUL,
148 tasks/27 executed in1m19s. The initial default Java25 build failed; the first
networked JDK21 build stalled and was cancelled. No failed attempt counts as a pass.
Final checked-in `scripts/check_m5_android.ps1`: PASS, one test in16s after32.9s
build/2.7s install. It verifies native grant, warning access with push off,
preference confirmation and logout/two-account isolation. The PowerShell harness
returns the Flutter process exit result through a unique temporary receipt file;
its final run returned0. Earlier failed/interrupted attempts are not passing evidence.
After interruption, Docker was also stopped: a resumed device attempt failed to
reach the opening screen while API readiness showed PostgreSQL/Redis down.
Restarted Docker Desktop and existing services with POSTGRES_PORT=15433; migration
replay remained a no-op and6 Auth Emulator tests passed again in3.30s. The harness
now checks API dependency readiness before launching a device run.
Normal entry point restored afterward with `flutter build apk --debug --no-pub`:
PASS,32.6s. Artifact: mobile/build/app/outputs/flutter-apk/app-debug.apk (debug only,
default live authentication disabled). No release signing or participant deployment.

The original npx CLI cache failed with a missing @pnpm/network.ca-file module.
Installed the SAME pinned Firebase CLI in ignored tmp/m5-tools and started:
`node tmp/m5-tools/node_modules/firebase-tools/lib/bin/firebase.js emulators:start
--config firebase.json --project demo-hebat --only auth`.
This uses no Firebase login or real project credentials. Local API8005 uses the
documented emulator settings and POSTGRES_PORT=15433.

Android reproduction: start the existing isolated HEBAT_M0_API_36_1 emulator,
Auth Emulator and API8005, then from root run
`powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_m5_android.ps1`.
The script checks the owned AVD name, runs the grant/account-switch test, and grants
only the synthetic app's notification permission at its marker. JDK/adb paths are
parameters. Outputs are ignored tmp/m5-grant.log and tmp/m5-grant.err.
Android can terminate an app on runtime permission revocation; a first attempt to
assert denial within the same test process therefore did not complete. App-op-only
changes did not reliably change permission status either. Neither is passing UAT.
The Flutter integration runner removes its synthetic package on exit, so a proposed
second phase could not revoke that removed package. That harness approach was
removed. Native denial/revocation across restart is still a device acceptance gate;
simulated resume callback, widget tests and backend tests cover session sync and
queued revocation. The checked-in test makes no native revocation success claim.

Remaining gate: live FCM registration, persistent device rebind across process
restart, bounded real adapter timeout, lockscreen/deep-link and physical Android UAT.
Native iOS source remains uncompiled without macOS/Xcode. These results establish
the local fake lifecycle, not participant readiness, full R13 or OS push delivery.
M1 live identity, M6 providers/voice/privacy/budget and M7 deployment remain open.

## M5a historical implementation evidence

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

## At the M5a handoff (superseded by M5b above)

M5 remains partial: no warning preferences/device state API or Flutter warnings
screen, no push outbox/dispatch/cooldown/quiet-hour implementation, no Celery/Beat
or daily08:00 task. No FCM/LLM call or deployment was performed. Permission-denied,
revocation while queued, stale task, uncertain acknowledgement and provider outage
notification UAT require those later components. R02/R12/R13 and full M5 are not
accepted by these backend tests. Existing live M1/M6/M7 and iOS gates remain open.

Next slice: M5b confirmed preferences/device state plus retry-safe outbox with fake
push, latest-state dispatch eligibility and cooldown/quiet-hour checks.
