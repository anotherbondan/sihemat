> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M4 local planning evidence

Measured 26 October 2026, Windows working tree after M2 c656aad. No commit,
deployment, paid provider call, participant readiness or research outcome claimed.

## Scope and behavior

Confirmed schedules -> review/confirmation -> calendar projections -> explicit
partial realization -> read-only simulation. R02 remains partial because warning
preferences are M5; forecasts/simulations implement R08/R09 and the M4 portions of R10/R12.
No AI, voice, worker, warning persistence, push or deployment was added.

Migration003 adds confirmed schedules, effective-dated JSON rules, occurrence
resolutions, allocations and planning coverage. Migrations001/002 remain byte-for-byte
unchanged. Project+UID ownership, Psycopg sync profile locking, expected_revision
and owner-wide durable receipts remain shared with M2. Old request hashes exclude
allocations when omitted; independently constructed pre-M4 receipts replay with
the original result even when no current transaction exists.

Calendar rules support once, daily, weekly and anchored monthly recurrence.
Jan31 -> Feb28/29 -> Mar31. Changes affect original identities from tomorrow in the
profile timezone, preserve historical rules and reject loss/reduction of allocated
occurrences. Stop cancels future plans, retaining old unpaid obligations. A future
identity moved into an already-due obligation must be reviewed/closed before a rule
edit can remove it. Resolution requires a date, close/reopen choice and reason.
Identity remains schedule_id+occurrence_on while due_on may move.

Allocation is an explicit user choice; multiple partial transactions are supported.
Amounts cannot exceed actual or planned amounts, directions must match, and closed
occurrences cannot accept new allocations. A note edit can preserve a prior closed
occurrence's allocation. Transaction POST/PATCH can include allocations atomically;
omission/null preserves links, [] detaches them. Delete releases links in the same
DB transaction. The full actual affects current balance; only explicit realization
reduces future remaining. No matching based on dates/amount/category.

Projections start tomorrow and include the last date of30d/3m/6m/12m. One locked
snapshot and server as_of supplies ledger, versions, allocations, planning coverage
and threshold. Minimum uses future days only; current risk is separate. Today and
overdue unpaid occurrences remain unresolved, without silently shifting dates.
Missing/short coverage, unknown details or unresolved obligations produce
needs_review and null forecast risk while conditional future numbers remain visible.
Null threshold also produces null risk. Empty schedules need explicit confirmation
of no known schedules. Onboarding missing fields reflect actual current coverage,
and full onboarding remains incomplete because warning preferences are absent.

Simulations compare purchase500000 and selected monthly reduction200000 with the
baseline on the same snapshot/as_of. All money and deltas use backend Decimal.
The scenario cannot reduce below realization. It never changes any financial table,
revision or receipt. D07 compares complete30-day bases with identical time, zone,
threshold and rule version; only a new/earlier first breach deteriorates. Persisted
events and episodes are deferred. An optional backend-computed schedule_edit proposal
opens a separate form; only fresh review/confirmation can authorize a schedule edit.
A reduction to zero has no positive-amount edit proposal; stopping remains explicit.

Flutter uses existing constructor injection and StatefulWidget, with Jadwal/Proyeksi
navigation inside the account-scoped ledger screen. It provides review, edit/stop,
coverage, occurrence resolution, daily tables, basis/assumptions/completeness,
transaction realization choices and link detail, and baseline/scenario comparison.
Pending unknown outcomes retain payload/key and block double taps. Stale/invalid
writes require reload/review. Logout/account switch disposes pending planning state
and ignores late responses. Decimal strings are displayed without client sums.

## Independent examples

Shared contracts/examples/planning-v0.1.json is consumed by backend and Flutter:
opening2000000 -actual100000 -rescheduled remainder500000 -Feb600000 -Mar600000
-Apr600000 = -400000. Purchase500000 -> -900000. Reducing each of the four included
monthly occurrences by200000 ->400000. The original occurrence objects are unchanged.

DB/device fixture: opening2000000, three monthly expenses600000 => ending200000.
Actual150000 allocating100000 to the first plan gives B0=1850000 and remaining
500000+600000+600000 => ending150000. Purchase500000 => -350000; reduction200000
for three occurrences =>750000 (delta+600000). Actual spending above the allocated
part is not reclassified into recurrence.

## Environment and exact commands

HEBAT PostgreSQL on loopback15433 and Redis6379; all existing volumes and unrelated
containers preserved. Firebase Auth Emulator demo-hebat on9099, no Google credentials.
API test helper on8002 uses AUTH_MODE=emulator, FIREBASE_PROJECT_ID=demo-hebat,
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 and POSTGRES_PORT=15433. Default app auth
remains disabled; no live API/provider changes. Test DB schemas are synthetic and
removed only by their existing isolated fixture cleanup.

From backend with POSTGRES_PORT=15433:

| Command | Observed result |
| --- | --- |
| uv run ruff check . | Pass |
| uv run ruff format --check . | Pass,31 files |
| uv run pytest --run-integration --run-auth-emulator -q |73 passed,20.92s |
| uv run python -m app.export_openapi --check | Pass; typed extended runtime v0.2 |
| uv run python -m app.migrate |003 applied; subsequent run none/already current |

Tests cover calendar anchor/clamp, leap years, DST/local date boundaries, inclusive
final dates, calendar months vs90 days, threshold equality/negative balances,
conditional forecasts, independent scenario arithmetic, multiple partial payments,
over-plan actuals, allocation limits/directions, closed remainder edits/reopening,
stale revisions, concurrent retry and competing writes, cross-account/project
read/edit/stop/resolution ownership, pagination, rollback on receipt failure, and
preexisting M2 receipt compatibility. Real DB snapshots of all eight financial
and receipt tables are identical before/after both simulations and edit proposals.

From mobile, JDK21 daemon:

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home="C:/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot"'
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test integration_test/planning_flow_test.dart -d emulator-5554
flutter build apk --debug --no-pub
```

Final observed results on the final code:

| Command | Observed result |
| --- | --- |
| dart format --output=none --set-exit-if-changed lib test integration_test | Pass;21 files, zero changes |
| flutter analyze | No issues,2.9s |
| flutter test |33 passed,3s |
| flutter test integration_test/planning_flow_test.dart -d emulator-5554 |1 passed,52s after25.6s build/install |
| flutter build apk --debug --no-pub | Pass,25.3s; normal lib/main.dart entry |
| adb -s emulator-5554 install -r mobile/build/app/outputs/flutter-apk/app-debug.apk | Success |

The final Android flow also opens the backend-computed400000 edit proposal and
asserts revision stays unchanged until a separate confirmation, then cancels it.
It verifies the second account has no schedules, transactions or planning coverage.
Normal debug APK: mobile/build/app/outputs/flutter-apk/app-debug.apk.
SHA256: a1523e6b9e3647fe65269b8c80a4ebded9d6de524de2d21b67f55e1b996102b7.

Preparation checks also passed: python scripts/check_prep.py --workspace
(37 paths/12 reference calculations/10 NLP shapes),
python scripts/check_delivery_contract.py --validate-schemas (6 schemas/12 payloads),
and python -m unittest discover -s tests -p test_prep_safety.py (6 tests).
These are integrity checks, separate from application tests.
 Existing isolated
HEBAT_M0_API_36_1 AVD uses ANDROID_AVD_HOME=<repo>/tmp/m0-avds, no snapshots,
SwiftShader and Vulkan disabled. The original user AVD is preserved.

## Corrections and limits

The first backend run failed because Auth Emulator was not running and an existing
route-inventory test expected only M2. Started the pinned local emulator, updated
route inventory, fixed typed replay serialization, and reran the complete suite.
Initial Flutter failures included a missing optional fixture setup field and test
scroll/finder helpers; corrected and rerun. One Android build installed unsuccessfully
because the old AVD system_server had crashed (Invalid @IntRange in AppOpsManager),
leaving package/activity services absent. An adb reboot did not recover it; stopped
and relaunched the same owned AVD with no wipe/snapshots. A later device run reached
partial realization then failed to find offscreen simulation output. Corrected lazy
list scrolling and preserved baseline position while simulating. No failed run is
counted as passing. A passing subsequent full flow preceded the final proposal test.

Dates are explicit ISO text fields rather than polished date pickers. The schedule
page occurrence list initially covers30 days back/335 ahead; all older outstanding
items are exposed by projections and can open resolution review from there. Manual
realization choices cover180 days back/ahead, with pagination; old obligations can
be explicitly rescheduled for review. In-memory pending operations are not offline
sync and do not survive process termination. No large-history performance claim,
physical Android, live Google chooser, release signing, iOS/macOS, hosted CI,
participant readiness or predictive accuracy is established by these checks.

Next slice: M3 text transaction drafts and assistant history, fake adapter first.
M1 live Firebase/OAuth/pilot configuration and M5 warning lifecycle remain separate
gates; M4 does not clear them.
