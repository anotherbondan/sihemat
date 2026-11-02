# Android pilot operator runbook

Current commands/configuration: [deployment preparation](../deploy/README.md).
[Release-feature evidence](MVP_RELEASE_RESULTS.md) adds an image/role launcher,
schema checks, self deletion, pending identity retry, deletion replay and explicit
study-completion tooling. They do not establish hosted deployment, backup restore
or participant readiness. D04 uses native Android SpeechRecognizer; the historical
Cloud STT credential/allowance entries below are superseded for this Android path.

[Railway evidence](RAILWAY_RESULTS.md) now records the actual five-service rollout
at https://api-production-fc736.up.railway.app, schema/HTTPS/Firebase checks and one
worker/scheduler. Local build URL settings were updated. Signed/device acceptance,
live model/push and managed backup restore/expiry are still open; do not substitute
health checks for those gates.

Owner: backend developer; Flutter developer owns APK/signing; user owns billing,
research completion and participant access. This runbook contains targets alongside
verified commands; Railway hosting is verified in the newer evidence above, while
managed backup restore remains unexecuted. Never run an invented command.

## Current setup and evidence

From repository root: `python scripts/check_prep.py` checks preparation only.
For a local ignored/untracked `.env`, use `python scripts/check_prep.py --workspace`;
packaging/CI use strict default mode. M0 updates only local image pins/DB host port;
credential values remain private and unchanged.
[SETUP_AUDIT](SETUP_AUDIT.md) is historical; refresh toolchain/engine/device status
during M0. Backend/Flutter install/test commands and evidence are in [QUALITY](QUALITY.md).
Keep locked dependencies, exact runtime versions and fresh-install steps when added.
Local API launch from backend:
`uv run uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8000`.
GET http://127.0.0.1:8000/api/v1/health/ready checks DB/Redis. M1 adds protected GET /profile and an explicit local migration runner; no deployed
URL, participant environment or release signing. Run `uv run python -m app.migrate`
from backend before profile use; it preserves data and rejects checksum drift.
Emulator/live authentication setup and required environment variables are documented
in backend README. Live project credentials/OAuth/pilot identities remain missing.
Fresh-install commands: [backend](../backend/README.md), [mobile](../mobile/README.md).
Keep local HTTP/debug builds separate from participant deployment.

## Credentials inventory (values never in this document)

| Item | Custodian/location | Readiness evidence needed |
| --- | --- | --- |
| Railway project/billing | User grants backend operator restricted access | Plan, usage limit, region, private DB/Redis, HTTPS URL |
| Firebase project/Admin credentials | User -> backend runtime secrets | Correct project/audience, revocation tests, Google provider enabled |
| Android Firebase config/OAuth | Flutter developer; project configuration | Package ID and release SHA certificates match Google login |
| OpenRouter restricted key | Backend runtime secrets | US$5 total cap, exact model/provider allowlist, fallback off |
| Google STT service identity | Backend runtime secrets | STT scope, id-ID configuration, privacy settings, US$1 allowance |
| FCM service identity/device token | Backend secrets/owner-scoped DB | Generic push, logout/revoke invalidation |
| Android release keystore/password | Flutter developer private secure store | Recoverable private backup, certificate fingerprint; never commit |
| PostgreSQL/Redis/backup credentials | Backend runtime secrets | Least privilege, no public DB, encrypted backup access |

Never print credential values while checking configuration. Extend ignore rules
for keystores/signing files before generating them. No backend secrets in Dart.

## Deployment and migrations (not executed)

1. Build/test a named commit with fake adapters. Provision Railway API, PostgreSQL,
   Redis, worker and exactly one Beat using the shared backend package. Measure
   all service/storage/network costs together; US$5 credit is not unlimited usage.
2. Set runtime secrets, pilot identity allowlist, TLS and explicit adapter flags.
   Missing identity/provider/cap configuration fails closed. Enable live providers
   only after synthetic evaluation, disclosure/privacy review and spending guard.
3. Back up before migrations. Record migration command, schema versions and result;
   apply one migration runner before new API/worker versions. Check compatibility
   and rollback/forward-repair on synthetic data; never delete a volume to recover.
4. Check liveness, DB/Redis readiness, worker lag, single Beat, auth/profile and two
   accounts. Run signed-device end-to-end flow and every release gate.
5. Record deployed commit, URL, migration version and results. A failing migration
   or readiness check blocks release. Revert compatible code or repair schema using
   tested procedures; a code rollback alone does not undo a destructive migration.

## Spending controls

Railway target US$5/month, ceiling US$10/month; operator configures available usage
controls and checks dashboard daily, including database/Redis/worker/Beat/volumes/
egress. Report forecast overspend early; do not drop required services silently.
Model allowance US$5 total; STT US$1 combined development/pilot, not monthly/per-user.
Existing Rp1000000 overall development/testing limit remains separate. Record actual
charges, reserved usage, currency conversion basis and fees; no fabricated balance.

Backend must atomically reserve worst-case permitted request cost before external
dispatch across API/workers, settle actual usage, account for provider billing
granularity and uncertain timed-out calls, and reject new reservations at the cap.
Provider billing alerts are supplementary, not a synchronous request guard. No
automatic model/provider fallback. Exhaustion disables affected provider calls;
manual/text and deterministic warnings remain. No configured cap means live off.

## Backup/restore and deletion rehearsal

Before release, create synthetic owners/ledger/chat/device/outbox, take encrypted
PostgreSQL backup, record checksum/schema/commit and restore into an isolated DB.
Compare owner-scoped counts and deterministic snapshots without exporting raw
participant data. Restore DB before queue access; reapply deletion tombstones/ledger
before serving traffic or starting workers so deleted data cannot reappear. Verify
deleted accounts/chat, preserved confirmed ledger after chat-only deletion, and
queued/in-flight jobs cannot resurrect data. Record exact backup/restore/purge
commands only once implemented, timestamps, operator and pass/fail.

Account purge includes Firebase identity/revocation handling, DB domain data,
devices, sessions, caches, jobs/results, outbox and team-managed backups according
to documented deletion handling. Keep only minimal deletion evidence needed for
restore safety with a documented expiry; don't retain deleted raw payloads there.
User declares research_completed_at; operator inventories storage/logs/backups/temp
files and completes operational cleanup <=30 days later. Record completion per
store and provider limitations. External questionnaires/interviews have the
research owner's separately approved retention schedule.

## Incidents and release handoff

On auth/isolation or data corruption incident, stop affected participant writes and
workers, preserve minimal metadata, notify research owner through the agreed
support process, rotate exposed secrets and test a fix with synthetic data before
resuming. AI/STT outage/cap: disable adapter, show fallback; FCM outage: retain
warnings and retry only eligible outbox entries. DB outage: show unavailable, no
false saved state. Recheck permissions/episode/cooldown before delayed push.

Final handoff must include APK path/URL and SHA-256, version, release certificate
fingerprint, tested commit, HTTPS backend URL, install/update/Google-login steps,
supported Android/device evidence, checks/results, costs and known limitations.
Test installation and update on a physical device. Do not attach signing secrets.
Participant readiness remains false until [QUALITY](QUALITY.md) gates all pass.
