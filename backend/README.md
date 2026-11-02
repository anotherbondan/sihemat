# HEBAT backend baseline

2 November feature update: live adapter selection (fake by default), durable USD
caps, participant consent, self deletion/anti-resurrection, completion/purge tools
and schema-aware participant readiness are implemented. Apply migration007 before
running this code. [Current evidence](../docs/MVP_RELEASE_RESULTS.md) and
[configuration/deployment](../deploy/README.md) supersede older absence statements
below. Real model/provider evaluation and hosted acceptance remain unverified.

Python 3.13.7 and uv 0.13.1. FastAPI health + Firebase-authenticated self profile and transactional SQL migrations.
M2 ledger/dashboard and M4 confirmed schedules/allocations/calendar projections/
read-only simulations are implemented. M3 adds fake text drafts, explicit atomic
confirmation and owner-scoped assistant history. M5a adds persisted deterministic warning episodes and authenticated GET /warnings.
M5b adds opt-in preferences/device state, durable outbox and a fake push worker.
Live LLM/voice/push and participant deployment remain absent. See docs/M5_RESULTS.md.

From repository root, copy `.env.example` to `.env` only if no local file exists,
set a private POSTGRES_PASSWORD, then `docker compose up -d --wait db redis`.
PostgreSQL binds 127.0.0.1:15432, Redis 127.0.0.1:6379. Existing volumes are preserved.

From backend:

```sh
uv sync --frozen
uv run ruff check .
uv run ruff format --check .
uv run python -m app.migrate
uv run pytest --run-integration
uv run python -m app.export_openapi --check
uv run python -m app.evaluation.llm_eval
uv run uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8000
```

`uv run pytest` explicitly skips real-infrastructure/auth-emulator cases.
The M6 evaluator prints a synthetic JSON PASS/FAIL report for all ten NLP fixtures,
validates the checked-in draft schema plus domain rules, and exits nonzero on failure.
It uses FakeLlm only, without database writes or provider/network calls. Its result
is not live model accuracy. The isolated Decimal cost guard is not wired to any
provider; cross-process persistence and live privacy/billing/routing remain gates.
See [M6 results](../docs/M6_RESULTS.md). No voice implementation is present in this
checkout; voice_transcript is still rejected. Fake remains the only adapter setting.
`--run-integration` requires PostgreSQL/Redis; profile tests create uniquely named
synthetic schemas and drop only their own schemas. Existing public data/volumes
are preserved. `python -m app.migrate` explicitly applies ordered, checksummed SQL
under one transaction/advisory lock; repeat is a no-op. Startup never migrates.
A schema mismatch/missing migration surfaces as profile 503; health readiness only
probes connectivity, not schema readiness.

Firebase emulator tests (Node 24, no Firebase login/project credentials): from root
start the pinned CLI, keeping it running in a separate terminal:

```sh
npx --yes --package=firebase-tools@15.34.1 firebase emulators:start --config firebase.json --project demo-hebat --only auth
```

Then from backend: `uv run pytest --run-integration --run-auth-emulator`.
CI wraps this command with `firebase emulators:exec` instead of a persistent emulator.
Backend tests set the emulator host locally within fixtures; no exported emulator
variable is needed to run the test suite.

For the Android integration test, start a separate local API from backend
(PowerShell, process environment only):

```powershell
$env:AUTH_MODE='emulator'
$env:FIREBASE_PROJECT_ID='demo-hebat'
$env:FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099'
uv run uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8001 --no-access-log
```

This mode accepts the official emulator's synthetic Google identities only on a
`demo-*` project, and is prohibited outside development/test. The Admin SDK reads
the host from process environment: a `.env` value alone is insufficient and fails
closed. Do not reuse emulator environment variables in a live shell.

For real Google verification set AUTH_MODE=firebase, FIREBASE_PROJECT_ID, a
nonempty comma-separated FIREBASE_ALLOWED_UIDS, and backend Application Default
Credentials through a private runtime credential path. Leave emulator host unset.
Enable Google in Firebase Authentication and supply matching mobile OAuth config.
Revocation/disabled/deleted-account checks require Admin user lookup permission;
missing credentials/network failures return generic 503, never another identity.
Signature/issuer/audience/time validation failures return 401, non-Google or pilot
allowlist denial 403. No tokens/raw SDK errors enter application logs/responses.
Actual project configuration and live device login remain unverified.

`GET /api/v1/profile` accepts Firebase ID token Bearer authentication. No owner
selector is accepted: owner is verified `(Firebase project, UID)`. First access
creates only a nonfinancial profile (timezone default, revision 0, onboarding false)
using INSERT ON CONFLICT; no balance, assumptions or consent are invented.
PATCH/DELETE profiles remain absent. M2 adds onboarding, manual transaction CRUD
and reconciled dashboard; request/response details are in docs/API.md.

On this host 15432 is occupied by another project. Preserve its containers and the
HEBAT volume. From root use `$env:POSTGRES_PORT='15433'` then
`docker compose -p hebat up -d --wait db redis`; set the same process override in
backend shells for migrations, API and tests. No credential changes are needed.

`/api/v1/health/live` -> 200 alive independent of dependencies.
`/api/v1/health/ready` -> 200 ready when both probes pass, otherwise 503 not_ready
with up/down states, never connection strings or driver exceptions. Liveness does
not establish DB health. Provider failures are not part of infrastructure readiness.

Settings load the root `.env` independent of working directory. Process environment
overrides it. Optional DATABASE_URL/REDIS_URL override split settings; do not put
URLs containing credentials on command lines. Settings allow development/test and
fake adapters only; production/live startup is rejected until later slices exist.
Probe connections use short timeouts and close after every check. Profile requests
use independent synchronous transactional connections; no ORM/pool introduced.

Versioned runtime OpenAPI is generated by `uv run python -m app.export_openapi`;
check parity before handoff. Runtime `contracts/openapi-runtime-v0.2.json` includes health and profile; the M0
health snapshot and future-domain design contract remain separate.

M3 Android integration uses the same local Auth Emulator configuration, with the API
started on --port 8003 (POSTGRES_PORT=15433), then from mobile run
`flutter test integration_test/assistant_flow_test.dart -d emulator-5554`. Only fixed
synthetic extraction examples are supported; no live provider mode or cost is enabled.


M5a: apply migration005 with the existing migration command before running this
version. GET /api/v1/warnings reconciles active episodes on refresh; confirmed
financial writes persist risk in the same transaction. No provider is called.
Push outbox/preferences/worker and mobile warnings remain a following slice.
See docs/M5_RESULTS.md for exact evidence and limitations.

M5b implements preferences, device permission/token state and a durable fake push
outbox. Apply migration006 before starting API or worker. In separate backend shells
with the same private DB settings and POSTGRES_PORT override:

```powershell
uv run celery -A app.worker:app worker --pool=solo --concurrency=1 --loglevel=WARNING
uv run celery -A app.worker:app beat --loglevel=WARNING --schedule=../tmp/hebat-celerybeat
```

Run exactly one Beat scheduler. One60s entry handles due outbox work and daily08:00
WIB catch-up. Windows solo-worker evidence is separate from Linux deployment checks.
The broker defaults to Redis database1 and queue hebat-warnings, JSON identifier
arguments and no result backend. REDIS_URL explicitly overrides the broker URL.
Fake completion is simulated, not FCM delivery. Claimed/uncertain events are not
auto-resent; do not reset them manually to bypass cooldown. Live push remains absent.
