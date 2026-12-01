> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Railway deployment slice — 2 November 2026

Base commit: `3f96453` (`main`). Scope: current Railway authoring, private Firebase
runtime credentials, startup/schema checks, reproducible image and read-only hosted
smoke. User authorizes Railway deployment. All five services are now running in
Singapore. API: **https://api-production-fc736.up.railway.app**. External HTTPS
smoke, migrations, Firebase runtime reads and scheduler/worker checks pass.
Signed Android/device UAT, live LLM/push and managed backup restore remain separate
acceptance gates. Last hosted verification:2 Nov2026, approximately11:15 UTC.

## Implemented

- `.railway/railway.ts` defines a dedicated `hebat-uat` project with PostgreSQL,
  Redis, API, worker and one Beat in Singapore. Docker root context, private URL
  references, shared runtime secrets, participant/Firebase mode, fake providers,
  migration-first API, schema-check worker/Beat and API readiness are explicit.
  Code upload uses `railway up`; no GitHub connection or autodeploy is assumed.
- Pinned `railway` SDK3.16.0 and TypeScript7.0.2 with npm lockfile. Type checking and
  executable graph assertions run locally; CI workflow now includes both checks.
  CLI5.71.0 was installed in the ignored task-local npm cache, not globally.
- Firebase Auth, identity cleanup and FCM share the in-memory service-account
  credential loader. Railway's private `FIREBASE_SERVICE_ACCOUNT_JSON` requires the
  expected project/type/token endpoint/key. Existing private ADC files remain
  supported. Ambiguous credential sources are rejected. Launcher refuses missing
  live credentials or emulator contamination with a generic error. No key file is
  written, and validation makes no Google network call.
- `scripts/smoke_deployment.py` checks HTTPS liveness/readiness and unauthenticated
  profile/ledger rejection. It rejects redirects/unexpected responses and prints
  only named pass/fail checks, without account writes, tokens or response bodies.
- [Deployment runbook](../../deploy/README.md) records cost inspection, private shared
  variable setup, reviewed plan/apply, API-first upload, one-Beat rollout, generated
  API domain, smoke and rollback limitations. Legacy JSON configs are historical;
  new services use Railway IaC. npm dependencies are excluded from prep inventory.

## Verification

| Check | Exact command/environment | Observed result |
| --- | --- | --- |
| SDK install | From `.railway`, `npm.cmd install --ignore-scripts --no-audit --no-fund`, task-local `npm_config_cache=ROOT/tmp/npm-railway` | Lockfile generated; SDK3.16.0/TypeScript7.0.2 |
| IaC authoring | From `.railway`, `npm.cmd run check`; `npm.cmd test` | TypeScript PASS;1 graph test PASS |
| Credential/identity/provider subset | From backend, `uv run pytest tests/test_firebase_credentials.py tests/test_identity.py tests/test_auth_emulator.py tests/test_settings_providers.py tests/test_release_features.py -q` |55 passed,14 integration skips; superseded by full run below |
| Full backend | From backend, `POSTGRES_PORT=15433`, `APP_ENV=test`, `AUTH_MODE=disabled`, task-local `npm_config_cache=ROOT/tmp/npm-uat`; `npx.cmd --yes --package=firebase-tools@15.34.1 firebase emulators:exec --config ../firebase.json --project demo-hebat --only auth "uv run --frozen pytest --run-integration --run-auth-emulator"` |205 passed in159.33s; no skips/warnings; includes11 new credential tests |
| Backend lint/format | From backend, `uv run ruff check .`; `uv run ruff format --check .` | PASS;59 files |
| Offline tooling | From root, `python -m unittest discover -s tests -p 'test_*.py'` |12 passed (7 prep,5 smoke failure-handling tests) |
| Delivery contract | From root, `python scripts/check_delivery_contract.py` | PASS; structural check only |
| Container build | From root, `docker build -t hebat-uat:local .` | PASS; imageID `sha256:7683485bad1227d346ac15adc030cf5edd1b4bcb20bf1357ba828d340b26d2de` |
| In-image contract/evaluation | `docker run --rm hebat-uat:local /opt/venv/bin/python -m app.export_openapi --check`; same image `python -m app.evaluation.llm_eval` | Runtime OpenAPI PASS; fake N01-N10 PASS |
| Actual image launch | Local loopback-only ephemeral container, `PORT=18080`, `AUTH_MODE=disabled`; urllib health/auth probes, `docker exec id -u`, `docker stop --time 10` | UID10001; liveness200; profile/ledger401; dependency-down readiness503; graceful exit0/no OOM; container removed |
| Missing credential startup | `docker run --rm -e AUTH_MODE=firebase -e FIREBASE_PROJECT_ID=synthetic-project -e FIREBASE_ALLOWED_UIDS=synthetic-user hebat-uat:local` | Nonzero exit, generic Startup refused; no Google call |
| Preparation/whitespace | From root, `python scripts/check_prep.py --workspace`; `git diff --check` | PASS; prep is separate from application behavior |

Early local tooling corrections: the graph test initially expected rendered
reference strings instead of the SDK's typed reference nodes; assertions now
verify actual reference nodes. A root unittest invocation accidentally ran from
backend with system Python and was rerun from root. The smoke URL test expected
ValueError instead of argparse.ArgumentTypeError; corrected without changing the
HTTPS input guard. Auth Emulator used alternate local hub/logging ports because
the default auxiliary ports were occupied; all205 backend tests completed.

## Cloud execution and remaining gates

CLI authentication is now verified. The Railway plugin remains unavailable in
this session (its installation card did not appear); cloud operations use CLI5.71.0.
The dedicated project is [hebat-uat](https://railway.com/project/26b88864-de1b-4c20-920d-4e9404714282),
ID `26b88864-de1b-4c20-920d-4e9404714282`, production environment
`c8b10b6b-e910-4ad1-8cb8-37fef1c417a4` in the user's existing workspace.

| Cloud check/action | Observed result |
| --- | --- |
| `railway whoami --json`; `railway list --json` | Authenticated; existing workspace has unrelated projects; dedicated HEBAT project created instead |
| `railway usage limit status --target workspace --workspace WORKSPACE_ID --json` | At inspection, workspace usageUS$3.4089, soft reminderUS$5, no hard limit. Shared-workspace limits were not changed. This is not HEBAT-only usage or an enforced HEBAT spending cap |
| `railway init --name hebat-uat --workspace WORKSPACE_ID --json` | Dedicated project created and root checkout linked |
| `railway config plan --file .railway/railway.ts --environment production` |5 additions,0 changes,0 destructions before apply |
| `railway config apply --file .railway/railway.ts --environment production --yes --json` | `ok=true`, status `applied`, no diagnostics; five resources created |
| `railway service status --service postgres --environment production --json` | SUCCESS/running; managed image `ghcr.io/railwayapp-templates/postgres-ssl:18` |
| Same status command for redis | SUCCESS/running; deployed image `redis:8.2` |
| Environment config plus `railway tcp-proxy list` for both databases | Two5000MB volumes in Singapore; no public DB/Redis TCP proxy; private networking enabled |
| Environment patch via authenticated CLI GraphQL, values piped on stdin | Shared Firebase project `hebat-7647b` and existing local pilot UID allowlist configured; shared allowlist sealing verified through name/isSealed metadata only |
| Subsequent IaC plan | Initially showed3 perpetual default-setting changes. After canonicalizing placement/defaults in the authoring file, reports configuration already up to date;0 pending changes |
| HEBAT usage query immediately after project creation |US$0 at that point; billing period16 Oct–16 Nov. Later runtime usage must be monitored separately |
| Follow-up HEBAT usage query while configuring notice |US$0.001096 reported for this project; PostgreSQL/Redis only. This is observed usage, not a monthly forecast or automatic hard cap |

The native IaC runner needs `railway.exe` on PATH even when the parent command
uses an absolute executable path. The first plan failed the SDK minimum-version
probe because it could not find that executable; adding the CLI bin directory to
the task process PATH fixed it. No SDK guard was bypassed.

Native readback also exposed a canonicalization difference: `deploy.region`
becomes `multiRegionConfig`, while Serverless-off/On-Failure defaults are omitted.
A second unchanged apply succeeded but repeated the same three default diffs.
The authoring file now uses `regions: {Singapore:1}` and the platform's omitted
defaults, retaining the explicit three-retry cap. TypeScript and the graph test
were rerun successfully. The final authenticated plan reports **already up to
date**; all three app placements read back as one Singapore replica. No service
was made serverless or given an additional replica to fix these metadata diffs.

A dedicated deployment SSH key was generated under ignored
`tmp/railway-uat-ed25519`; only its public key was registered with Railway (keyID
`de1b4284-6d59-4b7e-aaf9-494fdfb82217`). The CLI's key discovery ignored an arbitrary
file path, so registration used the inspected public GraphQL mutation. A subsequent
read-only SSH `SELECT version()` probe stalled without output and its task-specific
SSH child was stopped; no SQL result or live compatibility claim is recorded.
Database boot SUCCESS alone does not prove application compatibility with these
managed versions, which differ from local PostgreSQL17/Redis7.4.

The user pointed at `mobile/android/app`; its only JSON is `google-services.json`,
the Android client config for the correct Firebase project. It contains no Admin
private key and cannot authenticate backend revocation checks, identity cleanup or
FCM. The user was given the Firebase Service Accounts URL and ignored destination
`tmp/hebat-service-account.json`. At that checkpoint the complete Admin file was
unavailable; it was subsequently supplied and validated in the hosted rollout below.

The user subsequently placed a valid PEM private key in `.env` under
`FIREBASE_API_KEY`, without the service-account identity/project metadata. It was
preserved verbatim in ignored `tmp/hebat-firebase-private.pem` and the correct
public client API key restored from the existing matching-project client config.
Other `.env` values were verified unchanged. During that correction no private
material was printed, uploaded or inserted into an APK/commit. The complete Admin
JSON was subsequently uploaded only as a sealed runtime secret. The Android release script
now rejects PEM/JSON private-key material inside public build values before Flutter
runs. Synthetic PEM and JSON rejection checks passed without echoing input; an
ordinary public API-key value still reached normal required-field validation.

The user confirmed participant contact **Rasyad — rasyad.zulham@ui.ac.id** and
separate questionnaire/interview retention of at most30 days after declared study
completion. [Participant configuration](../../deploy/participant-notice.json)
contains the factual notice for current fake adapters, the actual contact and
the confirmed material-retention text. All four `STUDY_*` fields were validated
with participant Settings, written locally without changing other environment
values and committed to the dedicated Railway environment through a stdin-fed
patch. Readback of all four API runtime variables matched exactly. These values
do not establish research/release acceptance, backup expiry or live-provider review.

Credential delivery and the core hosted rollout are now complete. Managed backup
creation/restore/expiry, signed Android Google login and physical voice/push/UAT
remain distinct gates. This configuration intentionally keeps LLM
and push fake; enabling live providers requires the separately documented reviewed
settings and explicit IaC changes so later applies do not reset operator edits.

No paid model calls, live identity deletion, participant data purge, volume reset
or signing changes occurred. Initial cloud migrations were applied transactionally;
the pre-existing local public schema was left untouched. Cloud database runtime
can incur Railway usage within the authorized deployment task; no global hard cap
was installed on the shared workspace. Mobile was unchanged;
its56-test/debug-build evidence remains in [MVP_RELEASE_RESULTS](MVP_RELEASE_RESULTS.md).

## Hosted rollout — completed

The complete Admin JSON in ignored `tmp/hebat-service-account.json` passed local
key/project checks. It was added to shared `FIREBASE_SERVICE_ACCOUNT_JSON` with
`isSealed=true` through stdin-fed `environmentPatchCommit(skipDeploys:true)`;
name/isSealed metadata confirmed the seal without reading the secret back.
Read-only Firebase checks from both laptop and deployed container verified that
the existing allowed identity exists, is enabled and has a Google provider.
No identity was created, modified, deleted or used to fabricate an end-user token.

From repository root, each role was uploaded from the same unchanged backend
checkout with CLI5.71.0: `railway up --project PROJECT_ID --service SERVICE_ID
--environment production --ci --message MESSAGE`. All three commands exited0.
API was deployed first, worker after readiness passed, then the first/only Beat.

| Service | Deployment ID | Final status |
| --- | --- | --- |
| API | `8a7bcc77-e612-44a6-b0ed-a30d69c4a4cd` | SUCCESS, one active deployment, one public domain |
| Worker | `68b6f7cb-d493-44b1-aea9-84ebb7fb044a` | SUCCESS, one active deployment, private |
| Beat | `621a63f8-d186-4f0d-b842-ff6477464248` | SUCCESS, one active deployment, private |
| PostgreSQL | `12ead149-5b73-4da9-a741-a8e334d985ac` | SUCCESS, private |
| Redis | `14a71d72-0ea6-4a43-a1c8-000771ee91dc` | SUCCESS, private |

`railway domain --project PROJECT_ID --service api --environment production
--port 8000 --json` generated the observed URL.
Public domain is API only; no DB/Redis TCP proxies were introduced.

| Hosted verification | Observed result |
| --- | --- |
| API deploy logs, `railway logs --service api --environment production --lines 60 --json` |001–007 migrations applied; application startup complete on0.0.0.0:8000 |
| `python scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app` | PASS: HTTPS liveness/readiness, PostgreSQL/Redis up, profile/ledger401 without credentials |
| Malformed Bearer token |401 UNAUTHENTICATED; no account/financial writes |
| HTTPS `/openapi.json` versus `contracts/openapi-runtime-v0.2.json` | Exact JSON match |
| Direct SSH using task key, API domain target and `/opt/venv/bin/python -m app.launch check` | PASS: runtime configuration and migration checksums current |
| Read-only runtime diagnostic through SSH | PostgreSQL18.6, Redis8.2.11,7 migrations; Firebase allowed-account read PASS; no `/app/.env` in image |
| API process metadata | Application PID1 UID10001; SSH's separate diagnostic process is UID0, not the API process |
| Deployed backend Python/SQL manifest versus checkout | SHA-256 `b1951b25c872ad5e072385cef5ba0e0ccd18fdcfe810c1949f128724e1571cf9` matched |
| Celery control inspection through deployed API container | Exactly one worker replies; `hebat.warning_tick` and `hebat.warning_owner` registered, `hebat-warnings` queue bound |
| Later worker stats after Beat startup |5 scheduled ticks received;0 active/0 reserved jobs at inspection |
| Worker/Beat runtime logs | Both schema checks PASS;0 detected error entries during inspection window |
| Final `railway config plan --file .railway/railway.ts --environment production` | Already up to date, including retained generated API domain |
| Follow-up project usage | US$0.003352 reported; all five services accounted for. Observed usage, not a monthly prediction or an installed hard cap |

The first hosted OpenAPI comparison mistakenly selected the partial design file
`openapi-v0.2.json`; comparing against the existing runtime contract corrected that
check without changing the application. Native Railway SSH had previously stalled;
the official direct OpenSSH route worked with explicit BatchMode/ConnectTimeout
and the registered task key. Private command/build logs remain under ignored tmp.

Local `.env` API_BASE_URL and existing public Flutter build config
`tmp/hebat-firebase-client.json` now point at the verified HTTPS origin; no Admin
material was copied to client settings. No new APK was built in this hosted slice.
End-to-end Google login on the signed app, two-owner/device scenarios, an actual
warning episode/push and managed backup restoration are not inferred from these
metadata/health checks. LLM/STT/push backend adapters remain fake; Android voice
still uses the device SpeechRecognizer path described in the notice.
