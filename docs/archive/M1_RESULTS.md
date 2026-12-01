> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M1 local identity/profile evidence

Measured on 25 October 2026 WIB, Windows. Base commit e9c1ca5 plus the M1 working
changes; no new commit claimed. This is local engineering evidence, not full MVP,
live Google login, participant acceptance or research success.

## Behavior implemented

Firebase Admin 7.7.0 verifies ID tokens, Google provider, issuer/audience/signature/
time and revoked/disabled/deleted identities. Live mode requires a pilot UID
allowlist; missing config/provider availability fails closed. Default auth disabled;
explicit Auth Emulator mode is demo-project/local development/test only. Profile
ownership is composite project+UID, never a body/query/header selector.

Explicit transactional migration 001_profiles.sql creates only account profiles.
First verified GET /api/v1/profile bootstraps timezone default, revision 0 and
onboarding false with conflict-safe insert. No financial facts are confirmed by
this bootstrap. Profiles cannot be edited/deleted yet. Later resources must add
and test their own ownership predicates; M1 is no blanket isolation claim.

Flutter shows Indonesian login/config/error/loading/profile/logout states.
Google Sign-In obtains a Google credential; Firebase's official REST exchange
and refresh produce the Firebase ID token. ID token remains memory-only; refresh
credential persists via flutter_secure_storage 10.3.4. Android backup disabled.
Platform encryption uses Android Keystore; no claim of hardware-backed attestation.
Refresh/logout operations serialize, UID mismatch fails closed, one 401 refresh
retry, no redirects with credentials and no owner profile cache.

## Commands and observed results

Backend commands from backend, PostgreSQL 17.11 on loopback 15432 and Redis 7.4.11
on 6379 (existing M0 containers/volumes preserved):

| Command | Observed result |
| --- | --- |
| uv sync --frozen | Pass; 60 locked packages checked |
| uv run python -m app.migrate | Applied 001_profiles.sql on local public schema |
| Same migration command again | Applied none, already current |
| uv run ruff check . | All checks passed |
| uv run ruff format --check . | 23 files already formatted |
| uv run python -m app.export_openapi --check | Runtime v0.2 matches |
| uv run pytest --run-integration --run-auth-emulator | 53 passed, 7.13 seconds |
| HTTP ready/profile without credentials on API 8001 | 200 ready / 401 respectively |

Auth Emulator CLI 15.34.1 / Node 24.18.0 runs with firebase.json, project demo-hebat,
auth port 9099 loopback, UI disabled. Local CLI installed only under ignored tmp;
no Firebase account login/live project access. Backend API 8001 uses explicit
process auth emulator settings; see backend README. CI uses pinned npx
firebase emulators:exec to run the same backend command; hosted CI not observed.

The 53 cases include actual RSA-signed synthetic tokens through Admin verification
(local synthetic certificate responses, no real Google keys), invalid signature/
audience/issuer/expiry, pilot/provider denial, token revocation and disabled/deleted
accounts. Real PostgreSQL tests verify two owners, cross-project same UID separation,
concurrent bootstrap single row, migration repeat/drift/rollback and no raw token
logging. Missing profile schema produces a generic 503. Test-only verifier injection is rejected outside app_env=test. Emulator
integration uses the actual emulator/Admin SDK/PostgreSQL; no fake production route.
Synthetic test schemas are uniquely named and only those schemas are dropped.

Flutter commands from mobile, Flutter 3.35.7/Dart 3.9.2, JDK21 Gradle daemon,
Gradle8.12/AGP8.9.1/Kotlin2.1.0:

| Command | Observed result |
| --- | --- |
| flutter pub get --enforce-lockfile | Pass |
| dart format lib test integration_test | Final format parity: 14 files, zero changes |
| flutter analyze | No issues found |
| flutter test | 23 tests passed |
| flutter test integration_test/auth_flow_test.dart -d emulator-5554 | 1 passed, 14 seconds after build/install |
| flutter build apk --debug --no-pub | Pass; normal lib/main.dart entry rebuilt after integration |
| adb install -r normal app-debug.apk | Success on isolated M0 emulator |

Integration device: isolated HEBAT_M0_API_36_1, emulator-5554, Android16 API36.1,
SwiftShader/no snapshots; original user AVD preserved. Test completes synthetic
Google identity -> local Firebase -> API8001 -> PostgreSQL profile, restores from
actual platform secure store with a new repository and refreshes, logs out, logs
in as a different UID and clears secure storage. No live Google chooser involved.

Normal APK: mobile/build/app/outputs/flutter-apk/app-debug.apk, SHA256
511ad061144b4f97de495b04bb905375dde9cae0723e8c0079d1473e08ef0dd1.
Debug signing only; AUTH_MODE default disabled, no fake authenticated identity.
Screenshot is a local ignored artifact tmp/m1-normal-login.png; no participant data.

## Preparation checks

`python scripts/check_prep.py --workspace`: 37 required paths/local links,
12 synthetic financial references and 10 NLP expectations pass (not app tests).
`python scripts/check_delivery_contract.py --validate-schemas`: structural design
checks plus 6 JSON Schemas/12 synthetic payloads pass. `python -m unittest discover
-s tests -p test_prep_safety.py`: 6 pass. Normal app screenshot visually checked:
missing-config explanation, disabled Google button and public health link visible.

## Corrections and incomplete checks

Initial FlutterFire 7.0.1/native Firebase Auth25 build failed because Kotlin metadata
2.4 was incompatible with pinned Kotlin2.1. Native Firebase persistence also cannot
be configured off. Removed those mobile dependencies in favor of documented REST
exchange plus secure storage. Secure storage11.2 failed the Dart3.9 solver through
win32/Dart3.10; compatible10.3.4 is locked. These failed attempts are not passing
checks. An initial Ruff import ordering issue was corrected and lint rerun.

No live Firebase project ID/OAuth configuration, Admin credentials or pilot UID
list was found. Live Google sign-in, actual API-key restrictions, release signing,
physical Android UAT, iOS build/Keychain/URL scheme setup and hosted CI remain
unverified. Participant/production startup remains deliberately unsupported.
Migration backup/restore/deletion workflow and later domain isolation are M7 work.
No paid LLM/STT/push calls or Railway deployment; billing balances not inspected.

Next independent slice: M2 onboarding/opening anchor, exact manual ledger,
idempotent confirmation/edit/delete and dashboard. Live M1 validation can proceed
when project/OAuth/pilot configuration is supplied through private local paths.
