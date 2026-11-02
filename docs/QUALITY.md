# Pemeriksaan dan bukti

## Yang dapat dijalankan sekarang
`python3 scripts/check_prep.py` (Windows `py -3 ...`): file/link integrity, valid
JSON structure, reference fixture arithmetic, NLP shape expectations. Tidak
menjalankan FastAPI/Flutter/Celery, tidak membuktikan correctness production.
Local workspace with an existing `.env`: `python scripts/check_prep.py --workspace`.
This mode checks the file is Git-ignored and untracked without reading its contents;
strict packaging mode still rejects any `.env`. Neither mode is a full secret scanner.
`python -m unittest discover -s tests -p test_prep_safety.py` exercises that policy.
`docker compose config --quiet` memvalidasi Compose bila Docker tersedia dan .env
diisi. Actual Compose and application verification is recorded in M0_RESULTS.
`python scripts/check_delivery_contract.py` validates the versioned delivery design
contract, local references and synthetic example mappings (structural checks only,
not full OpenAPI/schema validation). With local jsonschema already installed,
`python scripts/check_delivery_contract.py --validate-schemas` additionally validates
example schemas/formats; record that separately from dependency-free CI.
Workflow `.github/workflows/preparation.yml` runs these two preparation checkers and
bernama jelas. Agent harus menambah job aplikasi setelah scaffold, bukan mengklaim
CI preparation sebagai passing backend/mobile tests.

## Installed application checks (M0/M1/M2)

From backend: `uv sync --frozen`, `uv run ruff check .`,
`uv run ruff format --check .`, `uv run pytest --run-integration`,
`uv run python -m app.export_openapi --check`. `uv run pytest` explicitly skips
real PostgreSQL/Redis/profile tests; it cannot prove infrastructure health.
From mobile: `flutter pub get --enforce-lockfile`,
`dart format --output=none --set-exit-if-changed lib test integration_test`,
`flutter analyze`, `flutter test`, `flutter build apk --debug --no-pub`.
Real API/emulator flow: `flutter test integration_test/health_flow_test.dart
-d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000` with running API/DB/Redis.
See backend/mobile READMEs for setup and the local JDK override. Application CI is
`.github/workflows/application.yml`, distinct from preparation CI. Hosted CI
execution is separate evidence from local command results.

## M1 checks and limits

M1 adds `uv run python -m app.migrate` and
`uv run pytest --run-integration --run-auth-emulator` (running local Firebase Auth
Emulator; setup in backend README). Signed synthetic JWTs are checked through the
actual Admin verifier with local test certificates; emulator tests cover real
Google-provider exchange, invalid temporal/audience claims and disabled/deleted/
revoked identities. PostgreSQL tests cover two owners, project separation, concurrent
profile bootstrap, migration repeat/drift/rollback and no token logging.

Flutter adds `flutter test integration_test/auth_flow_test.dart -d emulator-5554`
against API 8001, real local auth emulator and PostgreSQL. It checks platform secure
store restoration/refresh and owner switch/logout. Unit/widget tests exercise
refresh failure/rotation, owner mismatch/late responses, storage failure and retry,
logout-refresh serialization, disabled config and cancellation states. Runtime
profile fixtures are shared with backend. Exact results: [M1_RESULTS](M1_RESULTS.md).
Live Google chooser, pilot project configuration, physical Android, release build,
iOS Keychain and hosted CI remain unverified. These are not waived by emulator tests.

## Later milestone verification targets

M2 extends the same backend suite with exact ledger/reconciliation, timestamp and
amount boundaries, receipt concurrency/rollback, stale edits, deletion replay,
owner/project isolation and stable filtered pagination. Shared synthetic fixture:
contracts/examples/ledger-v0.1.json. Migration 002 preserves 001; migration tests
copy all installed migrations before injecting failing later migrations.
Flutter tests cover review, double tap, unknown save retry, malformed success,
stale conflict and clearing/discarding financial state on account switch.
`flutter test integration_test/ledger_flow_test.dart -d emulator-5554` exercises
opening/create/edit/delete and two accounts through Auth Emulator/API/PostgreSQL.
Measured results and local port override: [M2_RESULTS](M2_RESULTS.md). Schedules,
forecasts, persisted warning episodes and participant-readiness checks remain later.
Extend the actual checks above with domain migrations/DB constraints and participant
release evidence in their owning milestones. uv.lock/pubspec.lock and runtime pins
are supplied by M0; they do not establish later feature correctness.
Jalankan hanya checks yang relevan dulu, lalu required CI; tidak perlu mengulang
seluruh suite tanpa perubahan/risiko baru. Tidak mengarang coverage pass rate.

## Target suite yang bermakna
| Area | Kasus yang wajib dibuktikan ketika diimplementasikan |
| --- | --- |
| Domain money | Exact decimals, signed balances, zero/negative boundary, opening cutoff, local dates |
| Forecast | Delayed income, early expense, explicit recurrence, 31st/leap day, partial fulfilled schedule, prior actual not counted twice |
| Confirmation | No auto-write, valid/ambiguous/multiple, stale version, double tap, concurrent retry, modified body conflict |
| Scenarios | Purchase/expense reduction before/after ledger and assumptions identical |
| Isolation | Cross-owner read/update/delete/confirm, job/cache/device/history, logout/account switch |
| Alerts | Strict threshold boundary, resolve/reopen episode, duplicate task, cache invalidation, FCM fail with persisted warning |
| Notifications off | Denied initially and revoked later on Android/iOS; core flow and in-app warnings accessible |
| AI/STT | Malformed schema, hallucinated amount/date, input injection, timeout/rate/config error, no unapproved fallback, record->transcript->Send |
| Data lifecycle | Chat deletion keeps ledger, queued job can't resurrect deleted chat/account, temp audio removed on errors, backup restore respects deletions |
| Cost | Fake default, missing key no call, parallel reservation, cap exhaustion, retry/fallback counted |

## Fixtures
`tests/fixtures/financial_cases.json` adalah arithmetic oracle kecil untuk ledger
anchor + explicit dated remaining events, bukan seluruh recurrence implementation.
`tests/fixtures/nlp_cases.json` adalah evaluasi semantik sintetis, bukan statistik
akurasi model. Import sebagai data pada tests aktual M2-M6. Reference checker
menghitung ulang arithmetic oracle untuk mengecek kesalahan penulisan fixture;
produk tetap perlu dibandingkan dengan expected outcomes melalui public services.
Hitungan correctness jangan dipindahkan dari checker ke produk tanpa review.
Tambahkan tests baru untuk behavior nyata, bukan tests yang hanya menyalin kode.

## Android participant release gate — incomplete

Backend owns test/DB/deploy evidence; Flutter owns analysis/widgets/signing/device;
user owns research disclosure/access review. Deadline does not waive a failure.
M0 local baseline evidence is recorded in M0_RESULTS. Domain/participant-release
checks below are still pending; a debug emulator test does not establish them.

| Gate | Required evidence |
| --- | --- |
| Reproducible baseline | Frozen backend/mobile dependencies, fresh install, lint/format/tests, health/readiness dependency failures |
| PostgreSQL | Real migrated DB, two-owner isolation across routes/jobs/cache, atomic idempotency/concurrent confirms, stale conflict, edit/delete allocations |
| Financial services | Exact Decimal boundary/calendar fixtures, no double counting, incomplete-data states, scenario baseline/ledger unchanged |
| Warning policy | New/earlier breach at same as_of/threshold; same date/deeper/later/clock-only false; incomplete comparison; 08:00 daily; 21:00/08:00 boundaries; 24h per-type concurrency; resolve before deferred dispatch |
| AI/STT | Synthetic selected-model evaluation, strict schema/semantic checks, no write authority/fallback, parallel budget cap, 55s limit, transcript edit -> Send -> review -> confirm, temporary-audio cleanup on all exits |
| Lifecycle and outages | Chat delete preserves ledger; account delete and restore cannot resurrect; manual with AI down; warning persistence with push/LLM down; denied/revoked permissions; logout/switch isolation |
| Android | Flutter analysis/widget tests; signed release build installed and updated on physical Android; release Google login, microphone/FCM/permission lifecycle, large text/TalkBack |
| Operations | Railway HTTPS plus real backend/device UAT, one Beat, backup restoration and deletion/purge dry run with synthetic data, secret/provider privacy controls, measured cost status |
| Research | Reviewed consent/provider disclosures, pilot identities, questionnaire/interview retention/contact/withdrawal procedure, completion/deletion owner |
| Handoff | APK/checksum/certificate fingerprint, backend URL, tested commit, install guide, exact results and limitations; all R01-R16 traced to evidence |

Hosted Railway evidence on2 Nov2026 is in [RAILWAY_RESULTS](RAILWAY_RESULTS.md):
five running services, HTTPS/auth rejection/schema parity, live Firebase reads and
one worker receiving scheduler ticks. It does not close signed-device, real warning/
push, live-model or managed-backup acceptance in the table above.

For each evidence item record command or UAT steps, tested commit, environment/
device/OS, timestamp, expected/actual, pass/fail and artifact location. Never put
participant payloads/secrets in evidence. Installed M0 checks above are distinct
from future domain/release checks. iOS verification is separately pending.

## Installed M5 local checks

`uv run pytest --run-integration --run-auth-emulator` now includes warning episode,
notification eligibility/outbox/cooldown and real Redis/Celery worker checks. See
M5_RESULTS for exact local evidence and failed/corrected attempts. `flutter test`
includes warning review/retry and permission-session synchronization. The owned
Android AVD flow is runnable with scripts/check_m5_android.ps1 after starting the
local API8005/Auth Emulator. It changes only the synthetic app's notification
permission grant and account switching. Native revocation across process restart,
FCM delivery, physical-device UAT, iOS compilation and participant acceptance remain
separate gates.
