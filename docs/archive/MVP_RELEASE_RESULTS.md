> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# MVP feature completion and release preparation — 2 November 2026

Scope: finish the Android MVP feature paths and their local verification. User
deferred credential/account deployment work while feature implementation continues.
Base commit: `1f6094c`; changes remain an uncommitted worktree for review.

## Behavior implemented

- Fixed the Flutter const/AppBar compile failure. Restored active-screen coverage,
  occurrence allocation/review, schedule stop confirmation, purchase/monthly-reduction
  inputs, simulation results, assistant insight and confirmed history deletion.
  No financial arithmetic moved to Flutter; no simulation writes were added.
- Navigator/session repositories are bound to the authenticated owner. Account
  changes dispose old routes; profile and ledger logout share device revocation. Identity-only session logout is available when a participant declines a new notice; re-consent hides routes and preserves pending operation state.
  Unknown/stale operations retain existing review/idempotency rules. Changed notices hide private routes without discarding pending state and cancel hidden microphone capture; identity-only logout remains possible before new consent.
- Android SpeechRecognizer transcript remains editable until Send; request provenance
  can be `voice_transcript`. Visible 55-second timer, processing state, cancellation
  on pause/navigation and ignoring canceled native results prevent hidden submission.
  No application audio storage/upload or Cloud STT adapter was introduced.
- Native optional FCM registration, token refresh events, generic data-only message
  display, notification tap and secure owner-scoped persistent device binding.
  Permission denial never gates core screens. SDK auto-init/analytics are disabled.
- Explicit live adapter factory, selected OpenRouter route without model/provider
  fallback, schema/domain validation and exact usage metadata. FCM HTTP v1 uses one
  send attempt; OAuth preparation occurs outside the financial owner lock.
- Migration007 adds durable exact USD reservations across processes/restarts,
  uncertain-cost retention, total/request/owner-daily caps and overage shutdown.
  Account purge anonymizes cost into a shared total rather than resetting allowance.
- Versioned participant notice/confirmation, authenticated self deletion, complete
  domain purge, pending Firebase identity cleanup and anti-resurrection tombstones.
  Notice/configuration fingerprints require renewed consent after notice changes.
  Explicit study-completion tooling closes data entry and schedules DB purge at
  +29 days. Restore deletion replay defaults to dry run.
- Non-root shared Docker image, Railway role configs, schema-aware participant
  readiness, release signing configuration and a checked Android release build script.
  Hosted workflow also validates container packaging with synthetic evaluation.

## Verification

Initial failures found/corrected: Flutter compilation, hidden feature controls,
warning preference controls, stale-error visibility, large-text health layout,
route ownership/logout, lazy-list test navigation and canceled voice state.
Backend migration tests use isolated synthetic schemas in real PostgreSQL/Redis
on local port15433, preserving existing volumes and unrelated services.

Intermediate checks: original Flutter suite45 PASS; expanded suite52 PASS and
analysis clean; initial expanded backend182 PASS/6 Auth Emulator skips; first
container build and fake evaluator N01–N10 PASS. Final verification follows below.
The existing npx Firebase cache was broken (`@pnpm/network.ca-file` missing);
a task-local npm cache is used for a fresh attempt without deleting shared cache.

Final checks (2 Nov 2026, worktree based on1f6094c):

| Check | Exact command/environment | Result |
| --- | --- | --- |
| Backend full suite | From backend, POSTGRES_PORT=15433, APP_ENV=test, AUTH_MODE=disabled; task-local npm_config_cache=ROOT/tmp/npm-uat; `npx.cmd --yes --package=firebase-tools@15.34.1 firebase emulators:exec --config ../firebase.json --project demo-hebat --only auth "uv run --frozen pytest --run-integration --run-auth-emulator"` |194 passed in56.90s; no skips;1 framework warning |
| Backend lint/format | From backend, `uv run ruff check .`, `uv run ruff format --check .` | PASS;57 files |
| Runtime contract | From backend, `uv run python -m app.export_openapi --check` | PASS |
| Synthetic extraction | From backend, `uv run python -m app.evaluation.llm_eval` | N01-N10 PASS; fake only |
| Flutter | From mobile, `flutter analyze --no-pub`, `flutter test --no-pub --reporter expanded` | Clean analysis;56 tests PASS |
| Android build | From mobile, process GRADLE_OPTS selects local JDK21; `flutter build apk --debug --no-pub` | PASS; debug APK211359010 bytes |
| Container | From root, `docker build -t hebat-uat:local .`; `docker run --rm hebat-uat:local /opt/venv/bin/python -m app.export_openapi --check`; same image `python -m app.evaluation.llm_eval` | Build, runtime contract and N01-N10 PASS; non-root shared image |
| Preparation | `python scripts/check_prep.py --workspace`; `python -m unittest discover -s tests -p test_prep_safety.py`; `python scripts/check_delivery_contract.py`; `git diff --check` | PASS;7 prep safety tests; preparation is not application correctness |

Android artifact: `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
SHA-256: `0419E0D6D74D7FBF984E5A51FD1B5BC02C22C3D83BF02606CCA5879F7A072A4F`.
It is a debug-signed developer APK with live build settings off, not a participant release.

The fresh Auth Emulator rerun first exposed inherited private UID allowlist/emulator
settings in test fixtures and the evaluator CLI reading pytest arguments. Fixtures
now explicitly isolate fake adapters/identity settings; function evaluation defaults
to empty CLI args. No production allowlist/emulator guard was relaxed. Final full
suite passed after these corrections. Final run retained one Pydantic field-alias warning during concurrent app-factory testing; assertions passed and the warning was not suppressed. Lazy-list tests now scroll/settle and assert
that the intended pending operation actually started. A preparation parser bug
misread a valid angle-wrapped local link; containment checks remain enforced and
are covered by the new path test. No signing material/private environment was read
into output, and no existing application schema/volumes were reset.

## Remaining acceptance limits

No paid model calls, live FCM sends, Firebase identity deletions, study-completion
declaration, real-account purge or Railway rollout were performed. No signing key
was generated or replaced. A debug APK/container test does not establish participant
readiness. Actual provider routing/privacy/pricing evaluation, configured Google
release login, signing, physical-device voice/push/permission/tap, hosted CI, backup
encryption/restore/expiry, research notice/retention/contact review and iOS remain
external acceptance gates. Database lifecycle code does not automate managed backup
or provider erasure.

Run/configuration instructions: [deployment preparation](../../deploy/README.md).
Participant acceptance scenarios: [UAT checklist](../UAT_CHECKLIST.md). Do not mark
M6 live evaluation or M7 participant readiness complete from these local checks.
