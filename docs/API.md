# Kontrak API draft v0.2

Health (M0), authenticated GET /profile (M1), and the M2 ledger routes described
below and the M4 planning routes are implemented; remaining domain routes are design targets. M3/M5/M6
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

## M2 implemented ledger contract

The runtime v0.2 snapshot now also includes GET/PUT `/onboarding`, GET `/dashboard`,
GET/POST `/transactions`, and PATCH/DELETE `/transactions/{item_id}`. Shared
[synthetic ledger fixture](../contracts/examples/ledger-v0.1.json) is consumed by
backend and Flutter tests. All routes require the existing verified Firebase owner.

GET onboarding returns nullable opening_balance/opening_at/safe_balance, timezone,
financial_revision, onboarding_complete=false and missing_setup_fields. The initial
anchor is absent until confirmed. M2 supplies only the anchor and optional threshold;
income_schedules, expense_schedules and warning_preferences remain missing. R02 is
partial; anchor availability independently permits use of the ledger.

PUT requires expected_revision, opening_balance and offset-aware opening_at;
safe_balance may be null. Correcting an existing amount/time additionally requires
confirm_anchor_correction=true and cannot exclude any active transaction. Opening
time cannot be future. Threshold-only changes use this same explicit review flow.

POST and PATCH require expected_revision, amount, kind (income/expense), occurred_at;
category (1–80 characters) and note (1–500) are nullable. PATCH replaces all editable
fields, so omitted optional fields become null. Amounts are canonical decimal strings
with exactly two decimal places and at most 18 integer digits; maximum absolute input
999999999999999999.99. Transaction amounts are positive, safe_balance nonnegative,
and opening_balance may be negative. Excess precision and numeric JSON money are
rejected rather than rounded. Times require ISO 8601 with offset and must satisfy
opening_at < occurred_at <= server time. Future transactions are rejected; schedules
are M4. DELETE requires expected_revision as a query parameter and soft-deletes.

Every financial mutation requires a 1–128 character Idempotency-Key using letters,
digits, underscore or hyphen. Keys are unique per owner across operations. A receipt
stores operation, canonical validated body hash and original response atomically with
the mutation/revision increment. Same key/operation/body replays BEFORE revision or
resource checks, including after deletion; changed operation/body returns 409
KEY_CONFLICT. Receipts have no TTL: retain for the operational account lifetime,
with account purge/backup lifecycle implementation deferred to M7. expected_revision
mismatch returns 409 REVISION_STALE. Transactional failure rolls back all changes.

Successful mutations return financial_revision and transaction, onboarding or
deleted_id (unused fields null). GET list returns items, next_cursor and revision;
limit defaults 50, max 100. Optional start/end are inclusive offset-aware timestamps;
category matches an exact category. Ordering is occurred_at DESC, id DESC. Forward
cursor is the last timestamp|UUID, URL encoded by the client. Refresh after a revision
change; this is not a historical immutable listing snapshot. Absent/not-owned
transaction mutations return 404 after valid revision checks.

GET dashboard accepts inclusive local-date period_start/period_end. Defaults are
the current profile-local month through server as_of; future/reversed periods and
periods entirely before the anchor are rejected. It returns recorded_balance,
period_opening_balance, income, expense, period_closing_balance, category totals
(including category=null), opening anchor, coverage_start/partial_coverage, timezone,
as_of and revision. Period opening includes active transactions before period_start;
closing adds period income less expense. Current recorded balance includes all active
transactions through as_of regardless of the chosen reporting period. Partial
coverage explicitly starts at the anchor. All reads take the same owner-profile lock
as financial writers, giving one coherent committed basis. Negative balances remain.

safe_balance=null means current_below_safe=null, displayed as “Batas aman belum
diatur.” Otherwise only strict current balance < threshold is reported. No forecast,
warning episode, push, classification or schedule is produced. Routes preserve
error-envelope and Cache-Control: no-store conventions; DB failures return generic
503 LEDGER_UNAVAILABLE. Flutter never computes balances or category totals.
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

## M4 implemented planning contract

Migration 003 adds owner-scoped confirmed schedules, effective-dated rule versions,
occurrence resolutions, allocations and per-direction planning coverage. Existing
001/002 and M2 receipt hashes/results remain unchanged. All writes use the profile
lock, expected_revision and the same owner-wide Idempotency-Key receipts. A request
replay is checked before revision/resource validation. Projection/simulation POSTs
are read-only, require expected_revision, and never create receipts.

| Method/path | Runtime behavior |
| --- | --- |
| GET/POST /schedules | List confirmed schedules with historical/pending versions; confirm a new schedule |
| GET/PATCH/DELETE /schedules/{sid} | Read, confirm replacement from tomorrow local, or stop future occurrences |
| GET /occurrences?start=YYYY-MM-DD&end=YYYY-MM-DD | Inclusive due-date range, at most 367 dates; stable original identity and remaining amounts |
| PUT /schedules/{sid}/occurrences/{on} | Confirm due_on, closed and reason for this original occurrence identity |
| GET/PUT /planning-status | Read/confirm kind, confirmed_through, no_known_schedules and nullable unknown_details |
| GET/PUT /transactions/{item_id}/allocations | Read/replace explicit allocations; PUT requires revision and list |
| POST /projections | horizon 30d/3m/6m/12m and expected_revision |
| POST /simulations | Projection input plus purchase_amount/purchase_on and/or schedule_id/monthly_reduction |

Schedule fields: kind, positive exact amount, first_on, repeat
(once/daily/weekly/monthly), optional end_on/category, required source, optional
uncertainty. Unknown amounts/dates belong in planning-status. Creation may include
an explicitly reviewed historical first date; unresolved past/today occurrences
require review. Edits affect original occurrence dates from tomorrow, preserving
historical versions. An edit/stop cannot eliminate allocated occurrences or make
the amount lower than realization; detach allocations first. A future identity
rescheduled to an already-due unpaid obligation must be closed/reviewed first.
Stopping never deletes transactions or historical outstanding occurrences.

Schedule lists have UUID forward cursors; occurrence lists have integer offset
cursors, both default 50/max100. Reload after revision changes. Planning status is
bounded to the two directions. Allocation lists are bounded to100 entries per
transaction. All ownership uses verified Firebase project+UID; absent/foreign IDs
return404. Routes retain typed error envelopes/no-store; DB failures use the
existing generic LEDGER_UNAVAILABLE response.

POST/PATCH transactions optionally accept allocations=[{schedule_id,
occurrence_on,amount}]. Missing/null retains existing allocations on PATCH;
[] explicitly detaches them. Allocation sums cannot exceed actual amount or
occurrence amount, directions must match, and closed occurrences cannot receive
new allocations. Actual amount may exceed a plan, but only the explicit allocated
part fulfills it. Edit/delete and allocation validation share one DB transaction.
Old requests omitting allocations hash exactly as M2; old receipts still replay.

Projection uses one owner-locked read, one server as_of, profile timezone and
rule_version=m4-calendar-v1. It returns financial_revision, recorded/safe balance,
current risk, start/end, daily timeline, future minimum/ending balance, first strict
breach, remaining occurrences, unresolved due items, assumptions and issues.
Missing/short coverage, unknown_details or unsettled today/overdue items produce
needs_review and forecast_below_safe=null. Numerical future results and their first
conditional breach remain available. Missing threshold also yields null forecast
risk. No claim of safety follows an empty schedule list without explicit coverage.
Onboarding missing fields use actual current coverage; warning_preferences remains
missing and onboarding_complete stays false until the later slice.

Simulation recomputes baseline/scenario from the same snapshot/as_of. Purchases
must fall tomorrow through the inclusive horizon end; reductions select one
monthly expense schedule and may not reduce below already allocated amounts.
Returns both forecasts, an optional backend-computed schedule_edit proposal, exact
ending/minimum deltas and the D07 comparison using
30-day bases. Applying a scenario is a separate schedule form/review/confirmation.
No simulation changes ledger, schedule, revision, receipt or push state.
