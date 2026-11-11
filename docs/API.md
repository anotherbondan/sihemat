# Kontrak API draft v0.2

5 November financial explanations preserve existing endpoint/message shapes.
Projection/simulation reply metadata adds explanation_version and
explanation_outcome (validated_evidence/fallback/stale), alongside actual provider
usage metadata when available. Consent content/fingerprint now includes minimum
financial snapshot processing. No migration or mobile rebuild is required.

## 4 November lightweight conversation selection

`GET /api/v1/conversations?latest_only=true` returns zero or one active conversation
for the authenticated project/owner, ordered by `created_at DESC, id ASC`. It
returns `selection_order: "created_at_desc"` and a null `next_cursor`. The normal
UUID-paginated listing remains unchanged when the option is absent/false. Combining
`latest_only=true` with a cursor returns422; the existing limit validation remains.
The optional `selection_order` field is additive to AssistantResponse; other
responses leave it null. There is no database migration or financial mutation.

Flutter uses the explicit selection marker to distinguish this response from an
older backend that ignores the query parameter. Without the marker it follows the
existing pagination and chooses by creation time. Reloading an already selected
conversation reads its history directly; an explicit404 selects the latest active
conversation again. Other failures do not silently switch conversations.

## 4 November assistant chat queries

Conversation-message POST now accepts `intent=auto` (also the default). The
Flutter Send action uses auto; explicit `transaction` and `insight` remain
compatible. `/transaction-drafts` remains transaction-only. A bounded Indonesian
router recognizes current-month summary/category questions, conditional forecasts,
purchase scenarios and monthly schedule reductions. These read paths do not call
an LLM or depend on push permissions. Unrecognized transaction text retains the
existing advisory-draft/review/confirmation path.

Answers are persisted as existing owner-scoped message `content`, with optional
existing Dashboard `insight`, server reference time, base financial revision and
safe backend/rule/intent metadata. No migration or new response DTO is required.
The same profile lock and one server timestamp cover ledger, confirmed schedules,
coverage, calculations and message persistence. Replays reuse message references;
changed key/body and stale revision retain existing conflicts. Chat writes only
history/advisory receipts, never ledger, schedules, warnings or financial revision.

Default calendar question covers through the end of next month, showing current
and next month-end balances. Explicit 30-day/3/6/12-calendar-month horizons are
supported. Shared pure forecast has an internal `through` argument, constrained
to its horizon, to evaluate exactly the requested calendar endpoint and coverage.
Incomplete coverage, unresolved obligations and missing safe thresholds cannot
produce an unconditional safe conclusion. Snapshot answers retain their original
basis; Flutter flags answers whose financial revision differs from current data.

Purchase scenarios require one positive IDR amount and an explicit future date
(`besok` or YYYY-MM-DD). Missing/invalid details prompt a complete restatement;
no purchase date is invented. Reduction requires horizon and the explicit phrase
`untuk [confirmed monthly expense source]`; absent/duplicate names ask for a
choice. Existing remainder/allocation rules reject excessive reductions. No
schedule is silently chosen and no assumption proposal is applied. This is bounded
language support, not a general conversational planner; bare follow-up replies
are not a continuation mechanism. Other report dates use the existing date controls.

## 4 November transaction report

Authenticated, read-only `GET /api/v1/transaction-report?month=2026-10-01` accepts
the first date of a calendar month; omission selects the current account-local
month. Future, non-first-day and wholly pre-anchor periods return422. Missing
opening anchor returns409. The owner-profile lock, one server as_of and active
owner-only ledger rows supply the entire report; response uses Cache-Control:no-store.

4 November report refinement: `net_cashflow` is an exact decimal string computed
by the backend as confirmed period income minus expense; `cashflow_status` is
`surplus`, `deficit` or `balanced`. It excludes the opening balance and preserves
partial coverage. Presentation may hide zero cents but must preserve nonzero cents.

`summary` is the existing Dashboard DTO (including revision/timezone/as_of and
period closing versus current recorded balance). `months` contains up to six
calendar months ending at the selected month, with exact income/expense strings
and partial_coverage. Wholly pre-anchor months have null totals, never invented
zero history. Current month ends at server today. `items` contains the latest20
transactions of the selected local month (occurred_at DESC, id DESC); `has_more`
signals truncation of this preview only, never of the totals. `earliest_month`
and `latest_month` constrain month navigation. No ledger/revision/receipt writes,
LLM calls, schedule assumptions or warning changes occur.

3 November provider diagnostics/fallback: assistant message `provider_metadata`
now carries safe `failure_category`/`http_status` on failure, actual attempted
model and `fallback_attempted` where applicable. Success records actual provider,
model and `fallback_used`; a fallback success also records the primary failure
category/status. No raw provider body, exception text or credential is returned.
Privacy-blocked replies use an actionable Indonesian message; other failures
retain manual entry. Ledger confirmation and idempotency interfaces are unchanged.

## 4 November chart display metadata

`Day.daily_change` is an optional exact decimal-string net for that date,
computed on the backend. It is null on the opening-anchor day because there is
no known prior close; today's history change is partial through as_of.
`Projection.minimum_on` / `maximum_on` identify the earliest future date tied
for the lowest/highest projected daily close. These additive fields support
chart summaries and schedule-source annotations. Existing minimum_balance,
forecast/risk logic, ownership and write semantics are unchanged.

## 4 November projection history

Projection responses (including simulation baseline/scenario) additionally contain
`history`, daily `{on, income, expense, balance}` entries using exact money strings.
The range is30 days or3/6/12 calendar months before local as_of, capped by the
opening anchor, through as_of's local date. Today's value is partial through as_of;
its balance equals recorded_balance. Dates before the anchor are not fabricated.
History uses the same owner-filtered, non-deleted ledger and locked revision as
the forecast; scenarios do not alter it. `timeline` remains future dates only,
so existing forecast minima, risks and assumptions retain their meaning.

## 2 November release-feature additions

Runtime v0.2 now additionally exposes authenticated `GET /consent`,
`POST /consent` and `DELETE /account?confirm=true`. `GET /profile` and these account
routes use verified identity before consent; participant financial/assistant/warning
routes require acceptance of the current effective notice version. POST requires
`{"version":"THE_RETURNED_VERSION","accepted":true}` with a strict JSON boolean;
notice changes return409 and require reload/review. Repeated acceptance is idempotent
by owner+notice version and does not change financial revision. Responses include
notice/contact/retention, required/accepted flags and configured adapter names.

Self deletion accepts no owner selector, requires the explicit confirmation query,
and returns `deleted` plus `identity_cleanup_pending`. Domain data/device/outbox
purge and a minimal tombstone commit together; external identity cleanup may finish
later. Retry does not recreate data. Deleted account bootstrap returns410; operator
deletion replay also protects isolated restores. These account responses do not
carry `financial_revision`. Bearer authentication remains mandatory.

Assistant `input_kind` now accepts `text` and `voice_transcript`. Both carry only
user-reviewed text, never audio, and require explicit Send before drafting and
separate review/confirmation before ledger writes. Native speech recognition is
Android-only; there is no server audio ingestion/transcription endpoint.

Participant readiness additionally checks migration versions/checksums while
retaining the existing health response shape. These additions supersede historical
absence statements in the milestone descriptions below. Evidence:
[MVP release features](MVP_RELEASE_RESULTS.md).

Authenticated `POST /session/logout` with `{}` is identity-only, so a participant
can decline a changed notice and still revoke their delivery bindings. It revokes
only the verified owner's devices and pending outbox, changes no ledger/financial
revision, and returns `{"revoked":true}`. Repeating the operation is idempotent.
Flutter uses this conservative all-device fallback when ordinary per-device logout
is rejected for missing current consent, then clears the local binding/session.
Notice refresh hides private routes rather than discarding uncertain operations;
their original retry key/body remain available after renewed consent.

Health (M0), authenticated GET /profile (M1), and the M2 ledger routes described
below, M4 planning and M3 local advisory/history routes are implemented; remaining
domain routes are design targets. M5/M6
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
warning preference updates use a separate preferences_revision for notification eligibility.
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

## M3 implemented advisory text and history contract

M3 is a local fake-adapter slice. Live model/provider activation remains rejected by
settings until the D03 routing/privacy/evaluation/budget gates are implemented.
No automatic fallback, paid call, voice input, autonomous tool or deployment exists.
The synthetic adapter recognizes only the ten documented NLP fixtures; other text
returns clarification. This is not a general Indonesian NLP accuracy claim.

| Method/path | Runtime behavior |
| --- | --- |
| GET/POST /conversations | Owner list (UUID cursor,50/max100) or create with expected_revision and optional title |
| GET /conversations/{cid}/messages | Newest-first history, integer position cursor,50/max100, inline draft DTOs bounded100 |
| POST /conversations/{cid}/messages | Explicit text Send; intent transaction or insight; expected_revision |
| DELETE /conversations/{cid} | Confirmed chat deletion with Idempotency-Key; does not change financial revision |
| POST /transaction-drafts | Text extraction; optional conversation_id, otherwise creates a conversation |
| GET /transaction-drafts | Active owner drafts, optional conversation_id, UUID cursor,50/max100 |
| GET/PATCH /transaction-drafts/{did} | Read or explicitly review/correct the advisory item/effective timestamp |
| POST /transaction-drafts/{did}/confirm | Only this explicit use case can turn a draft into a ledger transaction |
| GET /transactions/{item_id}/details | Owner-scoped confirmed income_source/essentiality, financial_revision |

Send accepts text (nonblank,max4000), input_kind=text, intent=transaction/insight,
expected_revision and optional insight period_start/period_end. Extraction validates
all fields against the typed provider schema and domain constraints: no extra owner,
revision or action fields; positive exact string money, explicit ISO dates, at most
10 separate items, valid inferred_fields and consistent status/questions. Bad output
or provider failure produces an unavailable assistant message and no drafts/ledger
writes. Manual entry remains independent. Synthetic provider metadata records model,
prompt/schema/rule versions, latency and outcome without raw chat in technical logs.

Each draft has a separate server ID, version, base_financial_revision, reference_at,
profile timezone, fixed30-minute expires_at, proposal, proposed effective time,
time_source, reviewed flag, issues and status. A date alone proposes12:00 local for
a past date, or the server reference timestamp for today. The proposal is visibly
labeled and never commits itself. Missing/future/before-anchor dates and the same
local date as the opening anchor require explicit date/time clarification. PATCH
accepts expected_revision, expected_draft_version, the full item and nullable
explicit-offset occurred_at. It increments draft version, records user review and
rebases to current confirmed state without changing financial revision. An unchanged
default timestamp retains date_proposal provenance; changing it records
user_timestamp. No hidden precision is claimed from a date-only input.

Confirm requires current expected_revision, expected_draft_version, a reviewed,
unexpired, complete draft and valid effective timestamp. It composes the existing
ledger command into the SAME DB transaction/profile lock as the draft->transaction
link. Receipt, metadata, ledger row, link and revision commit or roll back together.
A unique draft confirmation and profile serialization prevent duplicate financial
writes, including different retry keys. Same key/body replays the original financial
receipt even after chat or transaction deletion; changed body/key-operation conflicts.
A confirmed sibling makes other drafts stale until each is explicitly reviewed again.

Transaction POST/PATCH additionally accept nullable income_source (1-120 chars) and
essentiality (mandatory/flexible/unspecified). Omission preserves these metadata on
PATCH; explicit null clears them. Old requests without these fields retain M2/M4
hashes and the original Transaction/Mutation response shape. The details endpoint
exposes metadata separately; Flutter provides review and optional manual edits.
No classification from the provider is authoritative before visible confirmation.

Every advisory write also uses the owner-wide Idempotency-Key namespace. Chat/draft
receipts retain only hashes and opaque references, not raw text/proposals. Retried
advisory operations resolve CURRENT owner-visible resources (and cannot resurrect
deleted content); financial confirmation receipts retain their exact original result.
Provider work runs outside the DB lock, then rechecks ownership and conversation
tombstone before persisting. A replay while work is in flight returns processing
history without another provider call. A crash can leave processing history; refresh,
manual entry or a new explicit request remains available, with live recovery deferred.

Deletion physically removes conversation messages and all sourced draft rows,
including confirmed historical drafts, and leaves a minimal conversation tombstone.
It preserves confirmed ledger transactions, their reviewed metadata, and financial
receipts. Chat creation/send/edit receipts cannot replay deleted content. Backup and
operational account purge/retention enforcement remain M7.

Insight uses the deterministic dashboard directly from a fresh locked snapshot,
never a model calculation or an old chat answer. It persists the basis/as_of/revision
with that message. Flutter labels old snapshots as historical after newer financial
writes. History is account-scoped backend data; no provider receives whole history
or account identifiers in this slice. Domain routes preserve authentication, generic
error envelopes and Cache-Control:no-store.


## M5a persisted warning episodes (26 Oct 2026)

`GET /api/v1/warnings` is implemented and authenticated. It reconciles under the
same project+UID profile lock used by financial writers, then returns active
`items`, `financial_revision`, server `as_of`, forecast `status` and `issues`.
Each item has an opaque `id`, rule, opened/evaluated timestamps, null resolved_at,
revision, evaluation_status, deterministic basis and optional D07 comparison.
Responses use Cache-Control: no-store; no owner selector is accepted.
Missing opening anchor returns needs_review/opening_anchor_missing with no items;
missing threshold adds safe_balance_missing. Forecast incompleteness never
suppresses factual current-balance risk.

Confirmed opening/ledger/draft-confirmation and schedule/coverage/allocation/
occurrence changes reconcile atomically with their financial revision and receipt.
Receipt replay creates no event. Threshold-only changes recompute ordinary risk;
D07 comparisons use complete before/after 30d forecasts at one reference timestamp.
A refresh never creates a deterioration event. Active episodes update in place;
factual recovery resolves them and a later breach gets a new UUID. Unknown risk
retains an active episode with evaluation_status=needs_review. Simulation is read-only.
Resolved episodes remain internal history; this API returns at most three active
rules. Push permission/LLM/provider availability is not consulted by this service.

This is M5a only: warning preferences/device APIs, durable push outbox, quiet-hour/
cooldown dispatch, daily Beat/worker and Flutter warning presentation remain absent.
The future PATCH /warning-preferences row above is still a design target.

## M5b local notification contract (26 Oct 2026)

Implemented authenticated, no-store routes:

| Route | Request / response |
| --- | --- |
| GET /warning-preferences | financial_revision, preferences_revision (0 initially), confirmed, push_enabled (false initially), enabled_types |
| PATCH /warning-preferences | expected_preferences_revision, explicit push_enabled and enabled_types; returns current preferences |
| GET /push-devices/{did} | Owner-scoped UUID, device_revision and permission; no token returned |
| PUT /push-devices/{did} | expected_device_revision (0 on first write), permission unknown/denied/revoked/permitted; optional secret token only when permitted |
| DELETE /push-devices/{did} | expected_device_revision query; revokes permission, removes token and returns current state |

Mutations require Idempotency-Key. Replays return CURRENT opt-in/device state, so
a retry cannot reinstate revoked permission or old preferences. Stale revisions
conflict independently of financial_revision. Receipts retain hashes, never raw
push tokens. Global token uniqueness prevents simultaneous cross-account binding;
revoke the old authenticated binding before another account registers the token.
Foreign/missing devices return404 on GET. A permitted device without a token
records OS permission but cannot receive push. No owner selector is accepted.

Saving preferences completes that onboarding field even when push is off. Profile
and setup completeness additionally require opening, threshold and current planning
coverage. Warning types affect push only; financial revisions remain unchanged.

New eligible episodes enqueue atomically. One event per episode; later opt-in never
backfills old episodes. Dispatch re-evaluates latest state and rebases the financial
revision when risk remains eligible. Recovery, unknown evidence, disabled preferences
or no permitted token cancel pending delivery. Quiet hours use fixed WIB21:00–08:00;
cooldown is rolling24h per owner/rule across devices. Deferred events stay pending.

Dispatch commits a claim before provider work, then rechecks eligibility under the
owner lock to serialize server-side revocation with sending. Fake work ends as
simulated, never OS-delivered. Uncertain acknowledgement/provider exceptions end
as uncertain; a crash leaving claimed work does not automatically resend it. Every
reserved attempt counts toward cooldown. This conservative default can miss a push
but prevents uncertain retries from sending twice. No HTTP dispatch/outbox API exists.

One60s Beat maintenance entry handles due outbox and daily08:00 WIB reconciliation
with catch-up after downtime. Jobs carry owner identifiers and cannot bootstrap a
deleted profile. API refresh remains independent of Redis/worker availability.


## RQ2 simulation clarification follow-up (4 November)

Existing auto Send can accept a short reply to the latest pending purchase-date
or monthly-expense-source question in that owner conversation. Persisted backend
message provider_metadata.query_context contains kind, text, waiting and expires_at;
null means no pending clarification. It is additive to the existing dictionary
contract. Context expires after30 minutes; new explicit topics or Batal end it.
No client financial state is accepted. Invalid replies retain the original question
and expiry. Replies recompute with current confirmed financial data, still require
expected_revision, and do not change ledger/schedules/warnings/outbox. Simulation
text includes baseline and scenario calendar month ends through the requested
horizon. No migration or endpoint change.

## Structured assistant presentation (11 November)

New auto summary/category/projection/simulation replies may include
`messages[].provider_metadata.presentation`, or null when no structured result is
available (for example, a clarification). The existing `content` and `insight`
remain backward compatible. This additive dictionary metadata requires no schema
migration or OpenAPI shape change.

Presentation schema_version `1` has `kind` (summary/categories/projection/simulation),
`title`, `subtitle`, `status` (recorded/complete/needs_review), `columns` (one display
column, or two for simulation), `rows` (label and display-string values matching
the columns), `explanation`, `next_step`, `assumptions`, `basis` and `notice`.
[Shared synthetic example](../contracts/examples/assistant-presentation-v1.json).
All display amounts, dates and conclusions come from the deterministic backend
snapshot. Flutter validates the display shape, renders literal text and never
extracts/recalculates financial facts from prose. Unknown/malformed versions fall
back to `content`; historical messages are not rewritten.

The new renderer shows one structured result instead of repeating `content` plus
`insight`. It keeps intermediate calendar month ends, collapses assumptions/basis,
and places revision-stale warnings before the result. If data changes while a
provider explanation is in flight, both legacy text and presentation are recomputed
from confirmed state; a new clarification clears the previous presentation.
Provider outages retain the prepared deterministic presentation. Existing advisory
provider selection, consent, ownership, receipt and confirmation rules are unchanged.
