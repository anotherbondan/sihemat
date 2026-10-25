# Kontrak API draft v0.2

Health (M0) and authenticated GET /profile (M1) are implemented; remaining
domain routes below are design targets. M2-M6
menghasilkan DTO typed dan OpenAPI aktual dari FastAPI, lalu menyelaraskan klien.
Base `/api/v1`; semua domain route terautentikasi. Owner hanya dari verified
current_user. Amount strings dua pecahan, currency IDR; timestamps offset-aware.
Dates schedule memakai timezone profil; ID opaque server-generated. Listing
memakai cursor/limit, bukan seluruh histori tanpa batas.

## M0 implemented health contract

Public `GET /api/v1/health/live` returns 200 `{"status":"alive"}` without probing
dependencies. `GET /api/v1/health/ready` returns 200 when PostgreSQL and Redis are
up, or 503 with `status=not_ready`; both return `Cache-Control: no-store`.
Readiness shape: `{"status":"ready","dependencies":{"postgres":"up","redis":"up"}}`.
Each dependency is `up` or `down`; no credentials/driver errors. The health 503 is
this typed readiness payload, not the domain error envelope below. Probes do only
SELECT 1/PING; worker/provider health and schema migration readiness are not claimed.
Actual generated schema: [health OpenAPI](../contracts/openapi-health-v0.1.json),
shared [success/failure fixtures](../contracts/examples/health-v0.1.json).

## M1 implemented identity/profile contract

Actual generated [runtime OpenAPI v0.2](../contracts/openapi-runtime-v0.2.json)
includes health and `GET /api/v1/profile`; shared synthetic
[profile/error examples](../contracts/examples/profile-v0.1.json) are consumed by
backend/mobile tests. Design OpenAPI below remains separate from runtime.

Bearer credentials must be Firebase ID tokens, verified by Firebase Admin against
project/audience/issuer/signature/time and revoked/disabled/deleted-user status.
Only Google identities are allowed; live mode additionally requires a configured
pilot UID allowlist. No body/query/header owner selector. Profile ownership uses
verified `(project, UID)` with a composite primary key and both SQL predicates.
First access atomically creates nonfinancial defaults only:
`{"timezone":"Asia/Jakarta","financial_revision":0,"onboarding_complete":false}`.
It does not establish an opening balance, assumptions, threshold or consent.

Missing/invalid/expired/revoked token -> 401 UNAUTHENTICATED;
non-Google -> 403 GOOGLE_REQUIRED; pilot denial -> 403 PILOT_ACCESS_DENIED;
identity configuration/provider outage -> 503 AUTH_UNAVAILABLE;
DB/schema outage -> 503 PROFILE_UNAVAILABLE. Error envelope below, request ID,
no-store; 401 has WWW-Authenticate Bearer. No profile update/deletion endpoints yet.
Local emulator accepts synthetic tokens only with explicit demo-project settings;
normal disabled auth never creates a test identity. Mobile exchanges Google
credentials with Firebase directly; backend does not implement a token-exchange API.

## Konvensi
Errors: `{ "error": { "code": "DRAFT_STALE", "message": "Periksa ulang draf.",
"request_id": "...", "details": {} } }`. Details tidak memuat data akun lain.
401 unauthenticated; 404 absent/not-owned resource; 409 stale/duplicate key with
changed payload; 422 invalid/ambiguous required financial fields; 429 rate limit;
503 integration unavailable. Draft extraction yang ambigu adalah sukses draft
needs_clarification, bukan ledger commit atau server error.

Write financial state memakai Idempotency-Key per owner+operation+body hash.
Same key/same body replay result; changed body conflict. Unique constraint dan
atomic DB transaction, bukan hanya Redis lock. Key retention/window ditetapkan
M2 dan didokumentasikan (bukan TTL karangan yang mengizinkan double commit).
Draft confirm juga unique draft->transaction, tetap aman setelah key expiry.
expected_revision menghindari apply usulan berdasarkan state yang kedaluwarsa.

## Permukaan endpoint target
| Method/path | Kontrak inti |
| --- | --- |
| GET /health/live, GET /health/ready | Live process vs DB readiness, jangan expose secrets; worker health dipantau terpisah |
| GET/PATCH /profile | Timezone/preferences, expected_revision, pemisahan threshold dan izin OS |
| PUT /onboarding | Saldo/waktu acuan, income/expense assumptions, threshold dan preferensi; incomplete jelas |
| POST /transactions | Manual confirmed action, amount/kind/occurred_at/category/note; idempotent |
| GET /transactions | Owner list, date/category filters, pagination |
| PATCH/DELETE /transactions/{id} | Expected revision, recompute/invalidate, allocations consistent |
| POST /transaction-drafts | text, input_kind=text/voice_transcript, reference timestamp server; no user_id |
| PATCH /transaction-drafts/{id} | Koreksi yang belum commit; status dan version diperbarui |
| POST /transaction-drafts/{id}/confirm | Expected draft version + financial revision; transaction atomic; user-owned draft |
| GET /dashboard | period start/end, opening/current balance, totals, category summary, source revision |
| POST /projections | horizon=30d/3m/6m/12m, snapshot basis; return timeline/min balance/assumptions/warnings |
| POST /simulations | baseline revision + hypothetical occurrences/expense adjustment; read-only result |
| POST /assumption-proposals/{id}/confirm | Perubahan estimasi/classification/schedule; explicit consent, expected revision |
| GET /warnings | In-app states independent of push permission, freshness/reconciliation metadata |
| PATCH /warning-preferences | enabled types, push opt-in, snooze policy if configured |
| PUT/DELETE /devices/{id} | Owner binding, current permission authorized/denied/unknown, platform token lifecycle |
| GET/POST /conversations/{id}/messages | Owner-only, bounded context, server action classification, message pagination |
| DELETE /conversations/{id} | Remove chat/pending sources; do not delete confirmed ledger |

## Delivery extensions (design, not runtime)

Versioned [OpenAPI extension contract](../contracts/openapi-v0.2.json) and
[synthetic examples](../contracts/examples/delivery-v0.2.json) cover this handoff.
This is a partial design contract; domain endpoints above must gain typed runtime
schemas/examples before each feature starts. Backend owns changes; Flutter reviews
and uses identical DTOs for fixed mocks and HTTP repositories.

| Method/path (under /api/v1) | Contract |
| --- | --- |
| GET /profile | Firebase ID token in Authorization Bearer, owner from verified UID; auth smoke, not token exchange |
| GET /consent | Current disclosure version/link, acknowledgement and voice choice |
| PUT /consent | Explicit version acknowledgement/voice_processing choice, key, server timestamp; stale -> 409 |
| POST /transcriptions | Authenticated multipart audio <=55s and <=5 MiB (size default); id-ID; editable transcript only |
| DELETE /account | Recent Firebase authentication (default <=5 minutes), key; accepted deletion receipt, not completed claim |

Google/Firebase SDK sign-in produces the ID token; backend verifies issuer,
audience, signature, expiry and revoked/disabled identity. Non-pilot identities are
denied. Logout unbinds device, clears local state and signs out Firebase. Token
refresh/failure must not leak credentials. No application password endpoint.

Consent is a visible action; voice requires current acknowledgement and explicit
voice-processing choice, separately from OS microphone permission. PUT can withdraw
voice choice. Writes replay same key+body and conflict for changed body. STT reserves
budget before dispatch, validates actual duration/encoding rather than claimed
client metadata, cleans temp audio on every exit/crash recovery, never auto-sends
or creates an AI draft. 403 absent consent; 413 oversized audio; 422 invalid
duration/format; 429 allowance/rate; 503 provider/config unavailable.

Account deletion immediately tombstones owner, blocks domain work, revokes sessions/
handles Firebase identity and queues owner purge of DB/devices/cache/jobs/outbox/
managed backups. In-flight jobs and later sign-in cannot recreate deleted state.
No duplicate purge on retry; minimal receipt/deletion evidence follows SECURITY.
Recent-auth failure returns 401 requiring fresh Firebase sign-in. Acceptance is
not completed erasure; operator records completion/provider limitations in M7.

Assistant chat must route write intentions to proposal/confirm flows. It may call
read-only deterministic services for dashboard/projection/simulation; no arbitrary
SQL or writable LLM tools. Quote scenario amounts only after server validation.

## Draft shape
The provider-facing object conforms to [schema](../contracts/transaction-draft.schema.json).
Backend enriches validated output with draft_id, owner internal-only, expires_at,
draft_version, base_financial_revision and confirmation metadata. These server
fields are not accepted from LLM output. Provider draft menggunakan `occurred_on` (local date). Confirmation UI juga
menampilkan waktu efektif/timezone yang akan disimpan sebagai `occurred_at` dan
presisi sumber (date atau timestamp). Default waktu harus terlihat dan dikonfirmasi;
ambiguity pada opening cutoff meminta klarifikasi, bukan presisi waktu karangan.
Missing fields remain null with an explicit question; UI does not replace null by zero/current date silently.
Manual API creation needs no AI draft but must represent a deliberate Save action.
Draft valid only if all needed fields are resolved and reference/ownership match.

## Versioning and freshness
Any ledger/opening/assumption change increments financial_revision; threshold or
warning preference updates also invalidate affected risk results with a revision.
Every numerical AI explanation is tied to a snapshot version/as_of. Stale result
is visibly stale or recomputed; never silently apply it. JSON Schema is draft;
run contract parity tests when generating Pydantic/Flutter DTOs in M3.
