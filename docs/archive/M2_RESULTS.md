> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M2 local ledger evidence

Measured 26 October 2026, Windows, working tree following M1. No commit, deployment,
live Google acceptance, participant readiness or research success is claimed.

## Implemented behavior

R03, dashboard portion of R07, optional current threshold portion of R10, E01/E02,
and partial R02. Confirm opening anchor -> review/confirm manual income/expense ->
reconciled dashboard -> review edit/explicit delete. Opening 1000000.00 + income
500000.00 - expense 25000.00 = 1475000.00, computed only in backend Decimal code.
Negative balances are preserved. All input amounts have two decimal places and
at most 18 integer digits; no float money or rounding of excessive precision.
Offset-aware transactions must follow the opening anchor and not be future.

Migration 002 adds nullable opening/threshold fields, composite owner-scoped ledger
rows with soft deletion, and durable receipts; 001 checksum and existing profiles
remain intact. Verified Firebase project+UID defines ownership. Profile-row locking
serializes writes and coherent reads; financial revision increments in the same
transaction. Same operation/key/body replays before stale/resource checks, including
after deletion. Changed payload/operation conflicts; failed receipt insert rolls back
ledger/revision. Receipts have no TTL for the account's operational lifetime.

Dashboard uses profile-local calendar periods, server as_of, opening/closing/current
balances and category totals including uncategorized. Partial anchor coverage is
explicit. Null safe balance yields null risk and “Batas aman belum diatur.” Equality
does not breach. No forecast or persisted warning is implied.

Flutter uses Indonesian initial setup, Beranda, Transaksi, profile/logout, review,
confirmation and pagination. Strings are formatted for IDR without summing balances.
Timeouts retain immutable payload/key and honestly show unknown status. Stale data
requires reload and renewed review. Logout/account switch clears financial screens,
pending operations and ignores late responses. Pending operations are memory-only:
after app termination inspect refreshed ledger before starting a new operation.
The initial date is visible UTC ISO text alongside profile timezone; date-picker UX
is not implemented. Categories/notes optional; classification is deferred.

## Environment and commands

Existing HEBAT PostgreSQL volume and Redis preserved. Another project's running DB
occupies 15432, so HEBAT uses loopback 15433 for this run. Root PowerShell:

```powershell
$env:POSTGRES_PORT='15433'
docker compose -p hebat up -d --wait db redis
.\tmp\firebase-tools\node_modules\.bin\firebase.cmd emulators:start --config firebase.json --project demo-hebat --only auth
```

Auth Emulator uses demo-hebat, loopback9099; no live identity/provider calls.
Backend API on loopback8001 uses the README's emulator process variables plus
POSTGRES_PORT=15433. The isolated existing HEBAT_M0_API_36_1 AVD is reused with
ANDROID_AVD_HOME=<repo>/tmp/m0-avds, SwiftShader/Vulkan disabled, no snapshots,
no window/audio. Original user AVD and unrelated containers are preserved.

From backend, process POSTGRES_PORT=15433:

| Command | Observed result |
| --- | --- |
| uv run ruff check . | Pass after formatting/import correction |
| uv run ruff format --check . | Pass; 27 files already formatted |
| uv run pytest --run-integration --run-auth-emulator -q | 62 passed, 16.88 seconds |
| uv run python -m app.export_openapi --check | Pass; extended runtime v0.2 snapshot |
| uv run python -m app.migrate | Applied 002_ledger.sql; subsequent run applied none |

Real PostgreSQL cases cover duplicate concurrent retries, competing same-revision
writes, changed-body conflict, stale edit, rollback on receipt failure, deletion and
receipt replay, cross-owner/project read/update/delete isolation, maximum input and
large exact totals, tied-time cursor pagination and filters. Pure tests independently
check local month boundaries, current/period/category reconciliation, negative
balances, threshold equality and shared synthetic fixtures. Existing M1 cases remain.

From mobile, JDK21 daemon selected using:

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home="C:/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot"'
```

Android ledger integration passed on emulator-5554: setup, income/expense acceptance,
edit expense, delete expense, refreshed balances, logout, second account with no
transactions and separate zero opening, final logout/secure-store cleanup.
| Command | Final observed result |
| --- | --- |
| dart format --output=none --set-exit-if-changed lib test integration_test | Pass; 18 files, zero changes |
| flutter analyze | No issues found; 3.9 seconds |
| flutter test | 29 passed |
| flutter test integration_test/ledger_flow_test.dart -d emulator-5554 | 1 passed; 22 seconds after 34.0-second build/install |
| flutter build apk --debug --no-pub | Pass; normal lib/main.dart entry; 32.8 seconds |
| adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk | Success |

The final device flow also cancels delete review, verifies financial_revision remains
4, then explicitly confirms deletion. Normal debug APK:
mobile/build/app/outputs/flutter-apk/app-debug.apk, SHA256
9fda91283c010c3428023939fa207add46e4995c5e3219635a84ad9f3af9cdff.
Default AUTH_MODE remains disabled; this is not a configured live pilot APK.

Root preparation commands also pass: `python scripts/check_prep.py --workspace`
(37 paths/12 reference calculations/10 NLP shapes),
`python scripts/check_delivery_contract.py --validate-schemas`
(6 schemas/12 synthetic payloads), and
`python -m unittest discover -s tests -p test_prep_safety.py` (6 tests).
These are integrity checks, separate from application verification. Existing CI
commands automatically include the new backend/Flutter tests; hosted execution
and an automated hosted Android emulator job are not claimed.

## Corrections and limits

The first full run hit the unrelated PostgreSQL service on15432 and stopped Redis;
these were infrastructure failures, not passing checks. Preserved that project and
started HEBAT on15433. Updated old tests asserting only M1 routes/migration001.
Initial Dart conditional/index syntax and analyzer brace notices were corrected.
The first Android run built/installed but timed out in pumpAndSettle after delete;
replaced unbounded animation settling with bounded UI waits. The subsequent device
run passed in20 seconds after39.5-second build. Final review also replaced the delete
review's generic correction action with explicit cancellation and cleared stale
selection state; the device test now proves cancellation leaves revision unchanged.
No failed run is counted as passing.

R02 remains partial: confirmed schedules move to M4; warning preferences/episodes
remain M5. No AI, voice, external paid adapters, push, Railway deployment or schedule
inference was introduced. Live M1 Firebase/OAuth/pilot configuration, physical Android,
release signing, iOS/macOS and hosted CI remain separate outstanding gates. Account
purge/backup receipt retention enforcement is M7. Emulator checks establish local
engineering behavior only.

Next slice: M4 confirmed schedules, deterministic projections and read-only simulation.
