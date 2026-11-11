> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# UAT account access fix — 2 November 2026

The deployed backend initially restricted pilot membership to one UID. A second
Google account could authenticate with Firebase but received403
`PILOT_ACCESS_DENIED` on the authenticated consent endpoint. Flutter converted
that into the generic notice-load error. The research owner explicitly chose
access for all verified Google accounts and authorized implementation/deployment.

The existing local wildcard verifier change is now deployed with the sealed shared
`FIREBASE_ALLOWED_UIDS=*` value. Staging used
`environmentPatchCommit(skipDeploys:true)` before uploading compatible API source;
the old container retained its configuration until replacement was ready. Firebase
signature/project/expiry/revocation/Google-provider checks remain mandatory, as do
explicit consent and owner-scoped data access. There is no schema/API-wire change.

On the actual hosted container, read-only inspection confirmed wildcard membership,
matching deployed verifier code, Firebase mode/project and participant consent.
HTTPS liveness/readiness, PostgreSQL/Redis and unauthenticated profile/ledger401
smoke PASS. The user retried the previously failing account in the existing APK
and explicitly confirmed: **Pemberitahuan muncul dan bisa lanjut**. No fabricated
end-user token, production test identity, financial write or paid LLM call was used.

Flutter now distinguishes pilot-access denial, expired/changed authentication and
service/connectivity failure when loading or accepting consent. It preserves
retry, explicit acceptance and the existing exit action. HTTP401 still refreshes
once;403 membership rejection is not treated as a transient network failure.

## Verification

- `backend/.venv/Scripts/ruff.exe check backend/app/integrations/identity.py
  backend/tests/test_identity.py`: PASS.
- `POSTGRES_PORT=15433`, `python -m pytest backend/tests/test_identity.py
  backend/tests/test_profiles.py backend/tests/test_release_features.py
  --run-integration -q --tb=short`: **56 passed**, real isolated PostgreSQL schemas.
  Includes valid new Google UID, restricted-mode denial, invalid-project/expired/
  non-Google/revoked/disabled rejection even with wildcard, profile ownership and
  consent isolation.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub --reporter expanded`: **69 passed**, including distinct
  denial/session/outage messages and retry that still requires explicit consent.
- `flutter build apk --release --dart-define-from-file=ROOT/tmp/mobile-release.json`:
  PASS,75.5seconds; existing JDK21 selected through task-local `GRADLE_OPTS`.

## Updated release artifact

`build/releases/hebat-0.1.1.apk`, package `id.ac.ui.hebat`, version `0.1.1+2`,
52,952,911 bytes (50.5MiB). SHA-256:
`a838cac7d3ac4842a87c1e83f6188116284e2fead76b35b4da3a5315cd12bea1`.
An adjacent `.apk.sha256` file contains the checksum. The conventional
`mobile/build/app/outputs/flutter-apk/app-release.apk` also contains this build.

Android Build Tools36.1.0 `apksigner verify --verbose --print-certs` and
`aapt dump badging` PASS: version2, non-debuggable, same registered release signer
SHA-256 `46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1`.
Archive names contain no signing/Admin/environment files. Public production build
settings retain Railway HTTPS, Firebase, participant mode, FCM on, design mode off.
This APK was built/verified but not installed by the agent. The access fix already
works in the previous APK; updating adds clearer failure messages.

No user data was reset, no database migration was added, and no keystore was
replaced. Live Gemini evaluation still awaits the separately deferred OpenRouter
funding. Full release-device/voice/UAT and managed-backup gates remain separate.

## Final hosted rollout

API, worker, Beat, PostgreSQL and Redis each report SUCCESS with exactly one running replica. One worker answered the Celery ping; the final IaC plan has zero changes. The old Beat was stopped and its absence verified before starting its replacement.

- api: `32ca551a-7348-4b18-88f4-61f39216f160`.
- beat: `062349cc-e9a3-429b-b17a-3de82b1babdf`.
- worker: `264f3ad4-fbd5-40fc-b841-e679d14b44f6`.
