# Railway deployment and Android pilot

The local feature implementation is described in [release evidence](../docs/archive/MVP_RELEASE_RESULTS.md).
Current UAT API: **https://api-production-fc736.up.railway.app**.
API, worker, one Beat, PostgreSQL and Redis are running in the dedicated
[hebat-uat](https://railway.com/project/26b88864-de1b-4c20-920d-4e9404714282) project.
HTTPS/schema/Firebase/worker checks: [Railway results](../docs/archive/RAILWAY_RESULTS.md).
The local `.env` API_BASE_URL and existing `tmp/hebat-firebase-client.json` public
build config use this origin. Only configured pilot UIDs can log in. LLM/push
remain fake; signed APK, actual device UAT and backup restore are separate gates.

## Shared backend image

Build from the repository root: `docker build -t hebat-uat:local .`.
The allowlisted build context excludes local environments, signing material and
private data. The non-root image includes backend migrations, contracts and
synthetic NLP fixtures. API, worker and Beat use this same image.

The authoritative new-project definition is
[.railway/railway.ts](../.railway/railway.ts). It provisions PostgreSQL, Redis and
three Docker services in Singapore, using private database URL references, one
replica per role and no sleeping. Only API receives a generated public domain
after successful deployment; its target port is8000. No public DB/Redis proxy is
needed. Database volumes are provisioned by the Railway database helpers.

The old `deploy/railway.*.json` files are historical legacy-service examples.
Do not select them for a new service. Railway now uses Infrastructure as Code;
new services cannot opt into the deprecated JSON/TOML Config as Code, whose
remaining legacy reads end1 December2026. See the
[official migration documentation](https://docs.railway.com/infrastructure-as-code).

Source is intentionally omitted from IaC: upload this checkout from repository
root with `railway up`. A GitHub app connection and automatic branch deploys
are not required. Do not use `--no-gitignore`; ignored private files stay excluded.
Docker's allowlist independently restricts what enters the application image.

Deploy API first: its pre-deploy command explicitly applies transactional migrations.
Worker/Beat pre-deploy checks configuration and migration checksums without changing
schema. A participant API's readiness additionally checks the schema. The platform's
startup healthcheck is not continuous monitoring; monitor readiness/outbox/worker lag.
Back up before migrations, test a restore separately and retain the tested image/commit.

## Configure and deploy a dedicated project

Connect the suggested Railway integration to the intended account. Installation
and OAuth are user actions; a suggestion or chat choice does not establish access.
Alternatively the operator can use Railway CLI5.71.0 (`npx --yes @railway/cli@5.71.0`)
with an authenticated session. Commands below assume that CLI is available as
`railway`; commands contain no secret values.

When invoking a task-local executable by absolute path on Windows, also put its
containing directory on the task process PATH: the SDK's CLI compatibility probe
starts `railway --version` independently. An authenticated session alone does not
resolve a missing executable in that child process.

Validate tooling with Node24 (authoring only; application runtime stays Python):

```powershell
npm --prefix .railway ci --ignore-scripts --no-audit --no-fund
npm --prefix .railway run check
npm --prefix .railway test
```

Inspect the authenticated workspaces/projects before creating anything. Use a
dedicated `hebat-uat` project; do not apply this complete resource list to a project
with unrelated resources. IaC can remove omitted resources. For a new project:

```powershell
railway whoami --json
railway init --name hebat-uat --workspace ACTUAL_WORKSPACE_ID --json
railway usage limit status --target workspace --workspace ACTUAL_WORKSPACE_ID --json
```

Confirm D05's US$5 target/US$10 ceiling against the actual workspace billing and
usage limits before provisioning. A workspace hard limit affects all its projects;
do not raise/change limits on a shared workspace without considering those projects.
Five always-on services are not a promise of a US$5 bill. Measure usage after rollout;
a hard cap may take the prototype offline. No paid AI adapter is enabled by IaC.

Create these shared variables in the linked **production** environment using
Railway's private variable UI. `ctx.shared` references do not create their values:

| Shared variable | Required operator value |
| --- | --- |
| `FIREBASE_PROJECT_ID` | Actual Firebase project matching the service account |
| `FIREBASE_ALLOWED_UIDS` | Comma-separated Google UIDs, or `*` for the owner-approved all-Google UAT mode |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Complete private Admin service-account JSON; seal it |
| `STUDY_NOTICE_VERSION` | Reviewed human notice version |
| `STUDY_NOTICE` | Actual reviewed participant notice |
| `STUDY_CONTACT` | Actual research contact |
| `STUDY_MATERIAL_RETENTION` | Actual separately reviewed research-material retention |

Do not paste keys into shell arguments, chat, IaC or mobile builds. No emulator
host, local ADC path, inherited test identity or unreviewed notice belongs in this
environment. Participant mode fails closed if required settings are missing.

On2 Nov2026 the owner explicitly selected access for all verified Google accounts
for UAT. The deployed verifier must support `*` before activating that value;
older images interpret it as a literal UID. Stage the shared-variable update with
`skipDeploys:true`, deploy the matching API source, check readiness and actual
runtime mode, then update worker/one Beat. Firebase signature, project, expiry,
revocation and Google-provider checks remain mandatory. Opening UAT access does
not make consent or financial routes public; data remains scoped by verified UID.

Participant values are in [participant-notice.json](participant-notice.json).
They describe today's fake LLM/push setup. The research owner confirmed Rasyad /
rasyad.zulham@ui.ac.id and a maximum30-day research-material retention on2 Nov2026.
Operational app data/team backups retain their separate confirmed30-day ceiling
after declared study completion. Copy only `STUDY_*` fields to runtime settings;
do not copy review metadata or describe future OpenRouter/FCM calls as active.

`FIREBASE_API_KEY` is the client project's API key used by Flutter's Firebase REST
flow. A PEM private key does not belong there. Backend credentials use the entire
Admin service-account JSON, including project/account metadata, in
`FIREBASE_SERVICE_ACCOUNT_JSON` or a private ADC file. The Android release script
rejects recognizable private-key material in public build settings before invoking
Flutter; no such material belongs in an APK.

Plan privately, inspect the redacted diff for only the intended five resources,
then apply the same unchanged authoring file. Do not use secret-revealing plan flags or
`--confirm-destructive` to bypass an unexpected deletion:

```powershell
railway config plan --file .railway/railway.ts --environment production
railway config apply --file .railway/railway.ts --environment production --yes
```

For a committed release candidate, prefer `config plan --out .railway/uat-plan.json`
and `config apply --plan .railway/uat-plan.json` to pin the reviewed plan. The CLI
defaults its source-tree metadata to `HEAD:.railway`, so commit the authoring files
before using that default. Plan artifacts are ignored because they can contain
sensitive deployment metadata; never add them to source control.

Wait for PostgreSQL/Redis to be running. Upload API, verify its migration/startup
and readiness, then upload worker and finally Beat from the same unchanged checkout:

```powershell
railway up --service api --environment production --ci
railway deployment list --service api --environment production --json
railway domain --service api --environment production --port 8000 --json
python scripts/smoke_deployment.py --base-url https://ACTUAL_GENERATED_DOMAIN
railway up --service worker --environment production --ci
railway up --service beat --environment production --ci
```

`--ci` streams build logs; inspect actual deployment state separately rather than
equating upload/build success with readiness. The smoke checks HTTPS, DB/Redis
readiness, liveness and unauthorized profile/ledger rejection without creating data.
It does not establish successful Google login, owner isolation, worker processing,
real push, consent or mobile UAT. Verify a synthetic scheduled warning through the
worker and the two-owner/permission-off scenarios before participant handoff.

For subsequent rollout, back up first. Stop Beat **before applying changed config
or uploading its replacement** with `railway down --service beat --environment
production --yes`, then verify there is no running scheduler. Stop/drain workers
too when a migration cannot safely coexist with old code. Deploy/check API first,
then worker, then one Beat. `numReplicas=1` and `overlapSeconds=0` do not alone
guarantee zero scheduler overlap while a new deployment starts. On failure leave
Beat stopped, inspect privately and restore the previous compatible image; do not
reset volumes or automatically reverse migrations. Generated API domains are
retained outside the authoring file, as required by Railway's IaC reference.

## Explicit participant/live settings

Use `.env.example` as a names-only inventory. Never copy backend credentials to
Flutter or commit runtime files. Local fake adapters remain default.

- `APP_ENV=participant`, `AUTH_MODE=firebase`, project and pilot UID allowlist.
  On Railway provide the sealed `FIREBASE_SERVICE_ACCOUNT_JSON` process variable.
  Auth, identity cleanup and FCM share the same in-memory credential loader;
  no key file is written. Existing private runtime ADC files via
  `GOOGLE_APPLICATION_CREDENTIALS` remain supported elsewhere. Choose one source.
  Startup checks key parsing/project locally without contacting Google; this is
  not proof of valid IAM permissions or a successful live login. No emulator
  variables may remain.
- Supply the actual reviewed `STUDY_NOTICE`, `STUDY_CONTACT`,
  `STUDY_MATERIAL_RETENTION` and human `STUDY_NOTICE_VERSION`. The effective
  consent version also hashes notice/provider configuration, so changed notices
  require renewed explicit consent. These fields are research-owner decisions.

Declining a notice still permits authenticated delivery revocation through
`POST /api/v1/session/logout`. It cannot create financial facts or bypass consent
for domain routes. A changed notice hides current routes and stops microphone
capture while preserving their pending retry state until accepted or logout.
- `LLM_ADAPTER=openrouter` requires the selected model, one exact provider slug,
  its response name, reviewed context length/token rates and explicit privacy/rate
  review flags. Routing enforces `only`,
  disabled fallbacks and supported parameters. Data collection/ZDR follow the
  explicitly configured and approved provider retention.
  These controls do not establish provider policy compliance by themselves.
- User instruction 3 November removes application budget blocking and provider
  `max_price` filters. Lifetime, owner-daily and request caps and the legacy DB
  disabled flag no longer gate calls, including after old uncertain reservations.
  Legacy cap environment variables are accepted but ignored. PostgreSQL usage
  accounting still records full-context estimates and exact settled costs;
  costs above estimates do not disable subsequent calls. Historical records and
  deletion accounting remain intact. OpenRouter's own credit/key restrictions
  still apply. No same-model retry is introduced.
- User-selected fallback is opt-in: `LLM_FALLBACK_MODEL=deepseek/deepseek-v4-flash`,
  `LLM_FALLBACK_REVIEWED=true`, `LLM_FALLBACK_CONTEXT_TOKENS=1048576`, and reviewed
  `LLM_FALLBACK_INPUT_USD_PER_TOKEN=0.00000009` /
  `LLM_FALLBACK_OUTPUT_USD_PER_TOKEN=0.00000018` at integration time. These are
  observed rates, not a price guarantee. Route is fixed to DeepInfra (`deepinfra/fp8`),
  ZDR and no-training filtering; provider auto-fallback remains off. One additional
  model attempt is permitted for timeout/unavailable endpoints or HTTP408/429/
  500/502/503/504/529, never configuration, privacy, billing or validation errors.
  Enabling the fallback updates the participant notice fingerprint and adds a
  processor disclosure: users must visibly accept it again before domain routes.
  New Android0.1.2+3 gives assistant-message requests25s for two bounded10s attempts;
  other repository requests keep their12s timeout.
- `PUSH_ADAPTER=fcm` uses ADC and FCM HTTP v1. Credential refresh occurs outside
  the financial owner lock. Dispatch performs one HTTP attempt after fresh episode,
  permission, quiet-hours and preference checks; uncertain acknowledgement consumes
  cooldown. A provider acceptance is not proof of Android display. Data payload
  contains only an opaque event ID; native Android renders generic text.

From backend, fake evaluation: `uv run python -m app.evaluation.llm_eval`.
After actual routing/privacy/rate review, the explicit paid command is
`uv run python -m app.evaluation.llm_eval --live`. It uses synthetic fixtures only,
the same durable usage accounting and strict schema/domain validation. No live evaluation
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
