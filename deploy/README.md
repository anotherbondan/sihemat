# Android pilot deployment preparation

The local feature implementation is described in [release evidence](../docs/MVP_RELEASE_RESULTS.md).
No hosted rollout, live-provider evaluation or participant acceptance is implied.
The user deferred account configuration/deployment while completing MVP features.

## Shared backend image

Build from the repository root: `docker build -t hebat-uat:local .`.
The allowlisted build context excludes local environments, signing material and
private data. The non-root image includes backend migrations, contracts and
synthetic NLP fixtures. API, worker and Beat use this same image.

On Railway keep repository root as the build context. Select the corresponding
config file for each service: `deploy/railway.api.json`,
`deploy/railway.worker.json`, `deploy/railway.beat.json`.
Set `SERVICE_ROLE=api`, `worker`, or `beat` respectively. Run exactly one Beat;
do not overlap old/new Beat instances during rollout. Provision PostgreSQL and
Redis privately. Inject `DATABASE_URL` and `REDIS_URL` through runtime references.
Only the API needs public HTTPS ingress; it listens on Railway's `PORT`.

Deploy API first: its pre-deploy command explicitly applies transactional migrations.
Worker/Beat pre-deploy checks configuration and migration checksums without changing
schema. A participant API's readiness additionally checks the schema. The platform's
startup healthcheck is not continuous monitoring; monitor readiness/outbox/worker lag.
Back up before migrations, test a restore separately and retain the tested image/commit.

## Explicit participant/live settings

Use `.env.example` as a names-only inventory. Never copy backend credentials to
Flutter or commit runtime files. Local fake adapters remain default.

- `APP_ENV=participant`, `AUTH_MODE=firebase`, project and pilot UID allowlist.
  Provide backend ADC using a private runtime service-account file and
  `GOOGLE_APPLICATION_CREDENTIALS`; no emulator variables may remain.
- Supply the actual reviewed `STUDY_NOTICE`, `STUDY_CONTACT`,
  `STUDY_MATERIAL_RETENTION` and human `STUDY_NOTICE_VERSION`. The effective
  consent version also hashes notice/provider configuration, so changed notices
  require renewed explicit consent. These fields are research-owner decisions.

Declining a notice still permits authenticated delivery revocation through
`POST /api/v1/session/logout`. It cannot create financial facts or bypass consent
for domain routes. A changed notice hides current routes and stops microphone
capture while preserving their pending retry state until accepted or logout.
- `LLM_ADAPTER=openrouter` requires the selected model, one exact provider slug,
  its response name, reviewed context length/token rates, USD lifetime/request/
  owner-daily caps and explicit privacy/rate review flags. Lifetime cap cannot exceed
  US$5. No alternate model or provider is used. Routing enforces `only`, disabled
  fallbacks, supported parameters, `data_collection=deny`, ZDR and maximum rates.
  These controls do not establish provider policy compliance by themselves.
- Budget reserves the entire reviewed model context at its higher token rate.
  This is deliberately conservative. Request/daily caps must accommodate that
  maximum. Reservations are PostgreSQL-backed across processes/restarts; uncertain
  bills retain the maximum, actual overages disable new calls. Daily accounting
  uses UTC and is separate from financial calendar calculations. No assumed price
  or currency conversion is supplied. Deleting an account cannot replenish budget.
- `PUSH_ADAPTER=fcm` uses ADC and FCM HTTP v1. Credential refresh occurs outside
  the financial owner lock. Dispatch performs one HTTP attempt after fresh episode,
  permission, quiet-hours and preference checks; uncertain acknowledgement consumes
  cooldown. A provider acceptance is not proof of Android display. Data payload
  contains only an opaque event ID; native Android renders generic text.

From backend, fake evaluation: `uv run python -m app.evaluation.llm_eval`.
After actual routing/privacy/rate review, the explicit paid command is
`uv run python -m app.evaluation.llm_eval --live`. It uses synthetic fixtures only,
the same durable budget and strict schema/domain validation. No live evaluation
was executed during this implementation.

## Signed Android release

Register application `id.ac.ui.hebat`, the actual release SHA-1/SHA-256 certificates,
Google OAuth Android client and web server client in the same Firebase project.
Native messaging is pinned with Firebase BoM 34.0.0; no native Firebase Auth or
Analytics dependency was added. SDK messaging auto-init is disabled; token retrieval
occurs after permission is granted. Denial leaves manual/forecast/in-app warnings usable.

Store `mobile/android/key.properties` privately, with `storeFile`, `storePassword`,
`keyAlias`, `keyPassword`. `storeFile` resolves relative to `mobile/android` unless
absolute. Never substitute the debug signer for a participant release.

Prepare an ignored public build JSON (for example `tmp/mobile-release.json`):

```json
{
  "API_BASE_URL": "https://YOUR_BACKEND",
  "AUTH_MODE": "firebase",
  "FIREBASE_PROJECT_ID": "YOUR_PROJECT",
  "FIREBASE_API_KEY": "YOUR_PUBLIC_FIREBASE_CLIENT_KEY",
  "GOOGLE_SERVER_CLIENT_ID": "YOUR_WEB_OAUTH_CLIENT_ID",
  "FCM_APP_ID": "YOUR_PUBLIC_ANDROID_FIREBASE_APP_ID",
  "FCM_SENDER_ID": "YOUR_PROJECT_NUMBER",
  "PUSH_ENABLED": "true",
  "PARTICIPANT_MODE": "true",
  "DESIGN_MODE": "false"
}
```

From root: `./scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json`.
The script checks configuration/signing, runs analysis/tests, builds release and
prints APK SHA-256. The app rejects design/emulator/unconfigured participant release
startup. Validate signer with the installed Android `apksigner` before distribution.

Install/update on a physical device and run [UAT](../docs/UAT_CHECKLIST.md).
Foreground/background/cold-start push, revocation, token rotation and SpeechRecognizer
availability/remote processing remain actual-device checks. iOS is a separate gate.

## Deletion and study completion

`DELETE /api/v1/account?confirm=true` purges the verified owner's domain data,
devices/outbox and consent, and retains a minimal deletion tombstone. Firebase
identity cleanup may be pending; the worker retries it. Local disabled-auth tests
simulate identity removal; emulator mode does not claim external identity cleanup.

Operator commands from backend (dry run unless `--apply` is present):

```text
uv run python -m app.maintenance budget
uv run python -m app.maintenance retry-identity-deletions
uv run python -m app.maintenance retry-identity-deletions --apply
uv run python -m app.maintenance reapply-deletions
uv run python -m app.maintenance reapply-deletions --apply
uv run python -m app.maintenance declare-completion --completed-at ACTUAL_ISO_TIME_WITH_OFFSET
```

Only after the research owner actually declares completion, repeat the final command
with `--apply`. It closes new application activity for that project and schedules
database purge at completion +29 days, leaving margin before the confirmed 30-day
ceiling. A conflicting declaration cannot silently extend retention. No completion
date was declared during implementation.

Before restoring a backup, preserve the latest deletion ledger separately and merge
it into the isolated restore; run deletion replay before exposing API/workers. The
tool only removes rows already covered by tombstones and reports counts, not raw
accounts. Actual backup creation/encryption/restore, fresh-ledger preservation,
expiry of managed backups by completion +30 days, and separate research-material
retention remain operator/research acceptance work. Database purge alone does not
prove backup/provider deletion. Do not run purge tests against participant data.
