# Keputusan dan asumsi

2026-11-05 CONFIRMED user choice: improve all existing chat intents using prompts
and examples, not fine-tuning. DEFAULT engineering implementation: static versioned
student vocabulary and bounded intent patterns; unclear negation/mixed intents
ask clarification. Preserve existing model/routing and confirmation boundaries.
No new personal context, dependency, live evaluation or deployment authorized by
this slice. Evidence: [Indonesian language](INDONESIAN_LANGUAGE_RESULTS_2026-11-05.md).

2026-11-03 CONFIRMED user override to D03: enable a fallback when primary is
unavailable; user selected DeepSeek V4 Flash after comparing cheap alternatives.
Primary remains google/gemini-2.5-flash-lite / Google AI Studio. Engineering
implementation: at most one additional attempt with deepseek/deepseek-v4-flash,
pinned deepinfra/fp8, response provider DeepInfra, data_collection=deny, ZDR=true,
reasoning disabled. Trigger only timeout, explicitly unavailable endpoints or
HTTP408/429/500/502/503/504/529. Never bypass privacy/policy/auth/billing/schema/
validation failures; never retry either model. Both attempts have separate usage
records. Reviewed public endpoint rates: USD0.09 input / USD0.18 output per million
tokens, observed 3 Nov2026, not a permanent price guarantee. New processor/model
changes the effective notice and requires fresh visible participant acceptance.
No fallback is enabled in default local fake configuration.

2026-11-03 CONFIRMED user override to D03/D23: "hapus mekanisme budget blocking".
Remove runtime lifetime/daily/request budget gates, legacy DB disabled gating,
and OpenRouter max-price filters. Preserve exact durable usage accounting and
historical reservations without resetting spend. Legacy cap configuration remains
accepted but ignored for rollout compatibility. Routing, privacy, explicit live
activation, no fallback and financial confirmation requirements remain. This is
a user-directed cost-policy change, not a research-report requirement or proof
of a successful live response. Deployment evidence must be recorded separately.

CONFIRMED = eksplisit di sumber; DEFAULT = usulan teknik yang boleh dipakai untuk
local implementation dan dicatat bila diganti; OPEN = belum disepakati, jangan
klaim final. OPEN tidak menghalangi pekerjaan lain yang memakai interface/fake.
Current user instructions dapat memperbarui keputusan; catat asal dan dampaknya.

| ID | Status | Keputusan/batas |
| --- | --- | --- |
| D01 | CONFIRMED | Flutter Android+iOS, FastAPI, PostgreSQL, Redis, Celery Beat/Worker, OpenRouter, FCM; orchestrator shared Python module (diskusi), bukan service baru |
| D02 | CONFIRMED | Google sign-in via Firebase Authentication; FastAPI verifies Firebase ID token and derives owner from verified UID; pilot identity access configured before release |
| D03 | CONFIRMED | OpenRouter model `google/gemini-2.5-flash-lite`, subject to synthetic evaluation; US$5 total credit limit; automatic model/provider fallback disabled. Exact upstream allowlist/privacy settings still require integration evidence |
| D04 | CONFIRMED | Android `SpeechRecognizer` default recognition service for the Android prototype, Indonesian `id-ID`; visible 55-second recording limit; no permanent application audio. Service availability, remote/on-device processing and retention must be disclosed; iOS voice remains a separate gate |
| D05 | CONFIRMED | Railway; target US$5/month, ceiling US$10/month across required services. Included usage credit is not unlimited usage. Credentials/billing provisioning owned by user |
| D06 | DEFAULT | Aggregate IDR per akun, Decimal/NUMERIC, API strings, Asia/Jakarta baseline, strict threshold '<', horizon calendar; rincian FINANCIAL_RULES |
| D07 | CONFIRMED | Confirmed financial change creates new 30-day shortfall or earlier first breach, comparing complete old/new forecasts at identical as_of and threshold. Recompute on relevant confirmed changes and daily 08:00 WIB; persist immediately; push new/reopened episodes only, at most once/type/24h; quiet 21:00-08:00 WIB and recheck before delivery. No snooze UI in initial pilot |
| D08 | DEFAULT | Modular monolith, direct provider adapters, uv/Python + pytest/Ruff, satu Flutter state approach sesudah inspeksi; dependency versions dipilih/locked M0 |
| D09 | CONFIRMED / OPEN | Research owner: user, supported by backend developer; participant contact Rasyad, rasyad.zulham@ui.ac.id (confirmed 2 Nov). No raw app-data research exports. Operational app data/team backups and separately stored questionnaire/interview materials each have a maximum30-day retention after declared study completion. Actual completion date, provider privacy review and hosted purge/backup evidence remain OPEN |
| D10 | CONFIRMED | Batas rencana Rp1000000 untuk development+testing total; bukan realisasi, bukan tarif bulanan |
| D11 | DEFAULT | Nonpersistent what-if snapshot, revision/idempotency, outbox untuk warning delivery; policy runtime dipastikan sebelum M4/M5 |
| D12 | OPEN | Widget home-screen, multi-wallet, offline queue dan brand; widget opsional, lainnya bukan MVP yang disahkan |
| D13 | DEFAULT | PostgreSQL 17 dan Redis 7.4 official image tags hanya infra lokal; patch/digest dikunci M0 sebelum digunakan sungguhan |
| D14 | DEFAULT | Baseline actual setelah opening_at, partial occurrence allocations; legacy import belum ada, penanganan ambiguity meminta klarifikasi |
| D15 | CONFIRMED | Full documented MVP signed Android APK + working backend by 31 Oct 2026 23:59 WIB; one full-time backend + one full-time Flutter developer; seven-day study follows accepted delivery; iOS verification separate; failed checks remain incomplete |
| D16 | DEFAULT | Material 3, Bahasa Indonesia, Beranda/Transaksi/Asisten/Proyeksi; warnings dashboard/list, settings via profile. UX tokens and API extensions are implementation defaults, not findings from the research report |
| D17 | DEFAULT | M0: Python 3.13.7 / uv 0.13.1, locked FastAPI/Psycopg 3 sync baseline; Flutter 3.35.7/Dart 3.9.2, http, constructor injection + StatefulWidget/FutureBuilder; JDK 21 Gradle daemon. Command-line Tools 22.0 for isolated API 36.1 emulator. No ORM/migrations/state package until needed |
| D18 | DEFAULT | Local PostgreSQL host port 15432 (5432 bind refused by Windows); Redis 6379; loopback only. PostgreSQL 17.11/Redis 7.4.11 official images pinned by inspected digest. No volume deletion |

| D19 | DEFAULT | M1 Firebase Admin 7.7.0 verifies Google ID tokens with revocation checks; live pilot UID allowlist mandatory. Explicit demo-project/local Auth Emulator only for development/tests; default auth disabled. Composite project+UID profile key; first GET creates nonfinancial defaults only |
| D20 | DEFAULT | Mobile Google Sign-In 7.2.0 plus documented Firebase REST exchange/refresh. ID token memory-only, refresh token in flutter_secure_storage 10.3.4 (Keystore/Keychain); Android backup off. Serialized session operations, no owner cache. Avoid native Firebase SDK persistence in ordinary preferences and incompatible Kotlin 2.4 metadata; retain M0 Kotlin 2.1/JDK21 |
| D21 | DEFAULT | Ordered SQL migrations via explicit python -m app.migrate: checksums, per-schema advisory transaction lock and rollback. Synchronous Psycopg per-request transaction, no ORM/pool. Public profile schema migrated locally; tests use unique synthetic schemas |
| D22 | DEFAULT | M6 readiness only: dependency-free validator for the current draft-schema subset; isolated in-process USD Decimal cost guard, 60s monotonic TTL, maximum 18 integer/12 fractional digits. Expired uncertain bills retain maximum cost; live cross-process persistence/pricing/configuration remain gates. No provider enabled |

## Konflik/ketidaklengkapan yang ditemukan

D23 implementation note: a changed participant notice hides private routes and
cancels microphone capture without discarding uncertain operation keys/bodies.
Identity-only POST session/logout revokes the verified owner's delivery state
without creating financial facts or bypassing consent for domain routes. Flutter
uses this all-device fallback only when ordinary per-device logout requires new
consent, so declining consent does not trap the user in a session.

2026-10-26 M2 user plan: ledger-first scope; schedules move to M4 and R02 remains
partial. Opening availability routes the app independently of complete onboarding.
Engineering implementation: migration 002 preserves profiles/001 checksum;
profile-row locks serialize financial mutations and coherent reads; immutable
owner-scoped receipts replay before revision checks and survive soft deletion with
no TTL for the operational account lifetime. Input maximum matches NUMERIC(20,2),
exact two-place strings, no rounding. IDR/Asia/Jakarta/strict threshold remain
documented defaults rather than research-approved policies. Monthly reports use
inclusive local dates; entirely pre-anchor periods are rejected. M2 pending mobile
operations stay in memory until resolved or logout; app termination does not provide
offline synchronization. Live M1 Google validation remains a separate gate.

Local verification uses POSTGRES_PORT=15433 because another project's running DB
occupies 15432. Existing HEBAT volume and unrelated project are preserved; use the
process override for API, migrations and checks. This is a local environment choice.
- Diagram menampilkan orchestrator sebagai kotak terpisah; diskusi menegaskan modul
  Python. Batas proses aktual adalah API dan Celery Worker yang berbagi modul.
- Lampiran UAT menulis periksa transaksi 'yang dicatat'. Syarat confirm sebelum
  simpan di bab 2/3 tetap berlaku. Jangan auto-commit untuk meniru frasa lampiran.
- Skenario what-if ada di lampiran walaupun daftar empat fitur MVP ringkas tidak
  menyebutnya. Tetap masukkan R09; jangan ubah simulasi menjadi transaksi nyata.
- Footer UAT memiliki label RQ2; pengalaman evaluasi pada rumusan utama adalah RQ3.
  Ini isu konsistensi laporan, bukan alasan mengganti behavior produk.
- User delivery plan resolves auth/model/STT/hosting and warning timing; integration
  credentials, evaluated routing/privacy and measured costs are still not evidence.

## Rekam perubahan

2026-11-02 UAT access decision (supersedes D19's restricted membership default for
this deployment): user explicitly selected all verified Google accounts after
another account could not load consent. Use `FIREBASE_ALLOWED_UIDS=*`, preserving
full Firebase/Google verification, owner isolation and explicit participant
consent. Restricted UID lists remain supported; empty configuration is not public
access. This is an owner-approved UAT policy, not a finding from the research.

2026-11-02 notice/contact/retention resolution: user requested suggested field
values, then supplied Rasyad, rasyad.zulham@ui.ac.id and explicitly accepted a
maximum30-day retention for research materials after declared completion.
`deploy/participant-notice.json` describes Firebase, Railway Singapore, Android
SpeechRecognizer and current fake LLM/push adapters. Separate questionnaire/
interview materials now have an explicit owner decision; this was not inferred
from the previously confirmed operational-data/team-backup ceiling. No actual
completion date or purge execution is implied. Update notice/provider wording and
renew consent before activating the reviewed live model/push configuration.

2026-11-02 D23 DEFAULT, implementation of the approved recovery plan: retain the
existing Flutter design while restoring its functional controls; owner-bound
navigator/repositories and shared push logout; native Firebase Messaging BoM34.0.0
without native Auth/Analytics; OS-backed device binding persistence. Voice remains
Android SpeechRecognizer, editable transcript -> Send -> draft review -> confirm,
with visible55s limit and cancellation on pause. No new STT provider.

Backend live selection is explicit/fake-default, with one provider slug/response
name, ZDR/data-collection filters and no fallback. Exact USD budgets reserve a full
reviewed model context at the higher configured token rate; daily limits use UTC.
The operator must supply reviewed rates/context/caps; no price was assumed or
provider activated. Request uncertainty consumes the reservation. Account deletion
aggregates its billing history into an anonymous lifetime total, preserving cap.

Consent version fingerprints notice/provider configuration. Self deletion commits
domain purge+tombstone before external identity cleanup, which may remain pending.
An explicit research-owner completion declaration closes further activity and
schedules DB purge at +29 days as margin for the confirmed <=30-day ceiling. No
actual completion date was declared. Managed backup/provider deletion remains
separate acceptance work; no retention/privacy approval is inferred. Migration007
is additive and does not rewrite prior migration checksums or financial receipts.
User deferred account deployment/configuration while completing MVP features.
Tambahkan: tanggal, ID, status baru, alasan, sumber keputusan, affected requirements,
migration/data impact dan checks. Jangan menimpa catatan confirmed dengan asumsi
agent. Label research hypothesis berbeda dari observed interview finding.

2026-11-02 UI review: user confirms cream/brick-red direction and the proposed
login layout/copy improvements. This supersedes the green UX_SPEC default.
Exact hex shades, spacing and heading size are implementation choices awaiting
visual review, not research-report requirements. Scope: shared Material theme,
login screen and an official local Google mark asset. No schema/authentication,
financial behavior, provider activation or data migration changes. R02 UX only.
Evidence and checks are recorded in UX_SPEC.

2026-11-02 follow-up: user approves the revised login screenshot and asks that
further UI development focus on phone screens, without web work. Subsequent UI
reviews use native Android emulator screenshots. Beranda layout changes still
require visual review in the screen-by-screen workflow. A separate debug-only,
read-only `mobile/tool/ui_preview.dart` supplies fixed synthetic fixtures; it is
not an authentication mode, API path or participant build. Normal main unchanged.

2026-11-02 Beranda: user approved implementing the proposed phone dashboard and
navigation. Confirmed direction: four main destinations, prioritized recorded
balance/period flows, concise setup reminder, readable dates and logout in Profil.
Engineering details: expandable reconciliation/category data, child navigation
locks during forms/unknown writes, and snapshot refresh when leaving a child.
Presentation-only date conversion supports Indonesian zones and UTC; other zones
are explicitly displayed as UTC with an explanatory label, without inferring DST
or changing profile data. No money arithmetic, backend contract, financial policy,
confirmation body, credentials or schema changes. Requirements R02/R07 UX, E01/E02
preserved. Evidence: UI_REVIEW_2026-11-02.

2026-11-02 visual follow-up: user explicitly replaces the cream background with
white on all pages and requests widget-like containers. This means in-app cards;
the optional OS home-screen widget (D12) remains unchanged. Shared white theme,
neutral text/outlines, subtle card shadows and brick-red actions are implemented.
Saldo, income/expense, setup and period detail are separate dashboard cards.
Exact spacing/border/shadow choices remain implementation defaults for visual
review. No data, financial rules, authentication or dependencies change.

2026-11-02 screen review follow-up: user approves the white/card-based Beranda and
requests moving to Transaksi. The next review retains white pages, thin card
borders and brick-red actions. The transaction layout proposal is presented for
approval before implementation, consistent with the user's screen-by-screen flow.

2026-11-03 UI authorization: user explicitly approves implementing Transaksi and
continuing directly into Asisten and Proyeksi without another approval step.
Scope remains phone UI, white surfaces, widget-style in-app cards and brick red.
Transaction actions move into a menu with explicit review before deletion; details
remain read-only. Assistant composition stays visible above navigation; typing
never submits. Projections expose conditional status and missing coverage, with
calculation details and simulation controls progressively disclosed. Null risk
also means the first-breach date cannot be concluded, rather than no breach.
No financial formulas, external providers, account policy or dependencies added.
Card spacing, menu placement and grouping are implementation choices, not research
findings. Evidence: UI_RESULTS_2026-11-03.

2026-10-25: user-supplied Android pilot/two-developer delivery plan confirms
D02/D03/D04/D05/D07/D09/D15. Affects R01/R04/R05/R11-R16. No data migration or
live service activated by this documentation change. D09 external research material
retention remains open. D16 and contract extensions are engineering defaults.
Verification: preparation checks only; application release checks pending.

2026-10-25 M0: D17/D18 engineering choices implemented with lockfiles and actual
application checks. M0 backend was development/test health-only, rejecting live adapter
and production settings. Release signing unconfigured (no silent debug signing of
release). Root local .env infrastructure port/image pins updated without changing
credential values. No paid/provider integration or deployment.

2026-10-26 M4 user plan: once/daily/weekly/monthly schedules; conditional numbers
with needs_review when incomplete; 30d/3m/6m/12m calendar horizons; explicit partial
allocations; local Firebase Auth Emulator without real Google credentials. These
are confirmed scope choices, not inferred from the research report.
M4 engineering choices: effective-date versions by original occurrence identity;
pending tomorrow rules may be reviewed/replaced before taking effect. Confirmed
historical first dates are allowed and create visible overdue review items. Stop
preserves past obligations; due moved future identities must be reviewed before
removal. Missing/null allocations preserves PATCH links, [] releases them; omitted
field preserves M2 hashes. Occurrence queries are bounded to367 dates with offset
pagination; schedule lists use UUID cursors, default50/max100. Scenario apply opens
a separate edit form with the backend-computed proposed amount for fresh review; Flutter does no
financial subtraction. D07 compares 30-day bases even when displaying3/6/12 months.
No dependency/provider SDK changes, paid calls or deployment in this slice.

2026-10-26 M3 engineering defaults: local fake extraction only; the ten fixed
synthetic examples are behavior fixtures, not NLP performance evidence. Advisory
writes reuse the owner-wide receipt namespace but retain hashes/opaque references;
retries resolve current visible resources to prevent deleted history replay.
Financial draft confirmation receipts retain the existing exact replay semantics.
Provider work is outside profile locks; completion rechecks a conversation tombstone.
Chat deletion removes messages and all draft payloads, retaining confirmed ledger
records and minimal tombstones/idempotency evidence for the operational account life.
Draft TTL is30 minutes from the server reference; it is not extended on correction.
A date-only proposal uses12:00 profile-local for earlier dates and reference time
for today; same-local-anchor dates require explicit time. The user sees and reviews
the effective timestamp before any financial write, and unchanged default provenance
remains date_proposal. Explicit correction rebases stale drafts; confirming one item
makes siblings stale. Classification/source metadata is confirmed with the transaction,
with separate detail reads and optional manual correction. Legacy omitted-field
request hashes and mutation response shape remain unchanged. Live D03 provider,
privacy/budget/evaluation and crash-recovery gates remain for M6; no activation was
implemented by interpreting this local fake milestone as authorization for paid use.


2026-10-26 M5a engineering default (D11): implement persisted episodes before
notification transport. One active episode per project+UID+rule, guarded by the
existing profile lock plus a partial unique index. Unknown/incomplete evidence
retains an existing episode marked needs_review; only a known false predicate
resolves it. Null/removed threshold is unknown, not recovery. New D07 triggers
retain before/after basis at one server timestamp; subsequent ordinary refreshes
preserve that comparison. Internal resolved history is retained for the operational
account lifetime; GET exposes active episodes only. Migration005 adds warning data
without rewriting existing financial receipts. No push eligibility, outbox or
scheduler is claimed by M5a; those remain the next slice. No new dependencies.

2026-10-26 M5b defaults (D11/D16): preferences start unconfirmed/off, offering all
warning types without automatic opt-in. Separate preference/device revisions keep
financial draft freshness independent. Permission-only devices without tokens are
ineligible. Receipt replay resolves current state. Only newly opened eligible
episodes enqueue; enabling later does not backfill old/cancelled events. Dispatch
chooses one most-recent permitted token across devices. A durable claim consumes
cooldown even on crash/uncertain acknowledgement, with no automatic resend. This
can miss a push; it is not an exactly-once OS guarantee.

One60s Beat entry handles due work and daily08:00 WIB catch-up using the shared
service and daily owner marker. Celery5.6.3/Kombu5.6.2/Redis client6.4.0 are locked.
The M0 Redis client8.1 required prerelease Kombu for this Celery line; stable
compatibility was chosen. Windows solo-worker evidence is separate from deployment.

Flutter adds warning list and explicit preference review/confirm. Native permission
is queried at authenticated startup/resume, requested only on a visible button.
Session device UUID/retry state is memory-only. The native gateway supplies no FCM
token. Persistent device rebind after process restart, real adapter timeouts, FCM
configuration and OS delivery/deep-link UAT are M6 gates before live activation.
Denial never gates ledger access. No live provider or deployment was activated.

2026-11-02 Railway engineering defaults: use current TypeScript IaC (SDK3.16.0,
CLI5.71.0, authoring Node24), dedicated hebat-uat project, Singapore private
PostgreSQL/Redis and API/worker/one Beat sharing the Docker image. Upload the
current checkout; no GitHub autodeploy is assumed. Participant mode and reviewed
research fields remain required; fake providers remain default. Seal a Firebase
service-account JSON runtime variable and load it in memory for all three Admin
consumers, retaining ADC compatibility elsewhere. No account credential, notice,
cost-limit change, backup policy or live acceptance is invented. Stop the old Beat
before any replacement/config apply; replica count alone is not a scheduler lease.

2026-10-28: user changes D04 voice implementation for the Android prototype from
Google Cloud STT to Android `SpeechRecognizer` default recognition service. This
affects R05/M6 and removes the planned US$1 Cloud STT allowance for this local
Android path. The app keeps the 55-second visible limit, editable transcript,
explicit Send and manual fallback. Service availability, remote/on-device
processing, provider retention and iOS support remain separate gates.

2026-11-03 Flutter CI engineering default (updates D17): pin CI to Flutter3.44.0 /
Dart3.12.0, matching the installed SDK and existing mobile/pubspec.lock. The old
CI SDK3.35.7 pins five transitive packages to different versions and rejects this
lockfile. Keep --enforce-lockfile and the committed dependency versions; do not
resolve packages afresh in CI or upgrade unrelated packages to fix SDK drift.
Historical milestone toolchain evidence remains historical. Hosted CI execution
is separate from local verification.

2026-11-03 opening-balance UI: user requests clearer nominal entry and a date-only
input. Use existing white/brick-red styling, Rp prefix, signed decimal keyboard
and separate optional threshold. Engineering default: date-only changes preserve
the timestamp's existing account-local clock and sub-second precision. This avoids
silently moving the backend opening cutoff to midnight or excluding transactions
when reviewing an existing anchor. Date-only display applies to opening input and
review; API timestamps and backend validation remain authoritative. No new money
rounding, grouping parser, automatic confirmation or financial arithmetic is added.

2026-11-03 assistant navigation: user requests a direct chat without selecting or
creating conversations. Remove the picker/title/new-conversation controls. Resume
the most recently created surviving conversation across all owner-scoped API pages;
keep the selected conversation on refresh. Legacy conversations remain stored and
are not merged or deleted by this UI change. If none exist, create one only after
explicit Send, then submit the captured message. Preserve each request's idempotency
key on uncertain retries. No message is submitted merely by typing or opening the
page. History deletion and financial draft confirmation remain explicit actions.

2026-11-03 projection display: user requests a graph as the primary view. Use a
daily line of backend timeline balances for baseline and simulation, without
resampling or smoothing. Keep zero visible for deficits; do not imply that zero
is the user's safe threshold. Exact selected values, account-local dates and
previous/next controls complement touch/drag. Keep incomplete-data status and
backend risk conclusions visible, with numeric summaries/table/assumptions under
details. Native CustomPainter needs no chart dependency. BigInt cents are used
only to normalize drawing coordinates; no forecast sums, minimum/risk predicates
or interpolation of financial values are calculated by Flutter.

2026-11-03 shadcn adoption (user-directed): use shadcn_flutter and its default
colors; the prior white/brick-red constraint is explicitly superseded. Pin0.0.53
because0.0.54+ requires Dart3.13 while the app/CI use Flutter3.44/Dart3.12. Keep
existing navigation/state/auth adapters with ShadcnLayer interop; use Zinc/Geist
tokens and real Card/PrimaryButton components in the shared UI and main flows.
Native inputs/pickers/menus/navigation remain and receive matching Material tokens.
This is incremental component adoption, not a replacement of financial behavior.
Record resolved transitive dependencies in pubspec.lock. API diagnosis is deferred
at the user's request; no live calls/deployment belong to this UI slice.

2026-11-03 palette follow-up (confirmed user direction): restore previous brick-red
primary #A34832 for components, retaining shadcn Zinc neutrals and Geist. Share
one overridden color scheme between ShadcnLayer and Material interop; focus rings
follow primary. This supersedes only the default Zinc primary, not the adoption
of shadcn components. No financial or account behavior changes.

2026-11-03 user-authorized audit/fix pass across all12 screenshots: preserve
shadcn/Zinc/Geist and brick-red primary. Use human labels instead of serialized
schedule objects, one functional warning-page header/back action, structured
profile settings and readable dates. Keep schedule/projection tabs available and
synchronize the parent's title without recreating the child or discarding state.
Assistant suggestion chips only fill text; they never submit it. Money prefill
formatting is reversible string presentation, canonicalized again on review.
Consent content, confirmation requirements, ownership and all backend financial
calculations remain unchanged. No new provider, dependency or deployment scope.

2026-11-03 reference-led visual redesign (confirmed user direction): use the
supplied finance-app images for composition, with white and brick-red #A34832
instead of their purple palette. Keep Geist and existing shadcn components;
introduce deep-brick headers, rounded white content sheets, warm neutral fields,
clear amount hierarchy and existing four-destination navigation. Do not import
banking/contact/top-up/transfer/scanner features from the visual references.
Flatten form sections instead of nesting outlined cards. Chart area tint is
presentation of the existing unsmoothed backend points, with the zero line and
exact selected values retained. This decision changes design only, not financial,
consent, account or provider policy.

2026-11-03 palette follow-up (confirmed user direction): the attached solid-color
reference contains RGB100,31,45 throughout, so use #641F2D as the exact primary,
superseding #A34832. Coordinate the existing gradient with deep #4C1722 and soft
rose-neutral accents. Apply shared tokens to shadcn, Material, chart and balance
cards. Preserve the approved layout, white content surfaces and all behavior.

2026-11-03 user-directed date/loading controls: date-only inputs use the account
calendar and preserve YYYY-MM-DD wire values. Timestamp controls use calendar plus
24-hour clock dial; remove manual ISO fields and keyboard toggles. Keep existing
timestamps/precision on date-only edits; an unknown draft timestamp requires both
date and clock confirmation before filling. Cancellation leaves it unknown.
Optional dates/timestamps can still be cleared. Jadwal receives an upcoming icon
and To Be Soon marker without deleting confirmed data or disabling existing flows.
Replace all progress bars/spinners with a reusable static UiSkeleton, including
compact button placeholders and accessible loading labels. No animation is needed
to communicate loading; controls retain existing busy/retry/confirmation locks.


2026-11-04 projection reference (confirmed user direction): one connected chart,
brick-red history followed by green future projection; history duration follows
the selected forecast horizon. Engineering presentation details: history uses
30 prior calendar days or subtracts3/6/12 calendar months with existing month-end
clamping, ending at the same server as_of. Truncate at the confirmed opening
anchor rather than inventing earlier balances. Daily history uses the current
confirmed ledger, including current edits/deletions, not past revision snapshots;
today is only through as_of. History is identical for baseline and scenario.
The existing owner-locked snapshot supplies history and forecast together; no new
write, provider, dependency, financial assumption or forecast formula.

2026-11-04 transaction report (user direction): add a report entry within
Transactions, following the supplied visual reference while retaining the HEBAT
palette. Engineering display defaults: account-local monthly reports, six months
of income/expense bars, and latest20 selected-month records. Reuse existing ledger
reconciliation for every total and ending balance. Missing pre-anchor history is
null, with partial coverage explained. The reference's bank card, bank branding
and payment-failure states are not account data and are not introduced. Reporting
is read-only; export formats are outside this slice.


2026-11-04 chart refinement (confirmed user direction, supersedes the green future
style above): use one brand-maroon accent, solid history and dashed projection.
Dynamic visual Y extent uses min/max of visible points with10% span padding;
flat series use10% absolute-value padding (minimum1 rupiah). Zero/safe-threshold
lines appear only within this extent. This is pixel normalization, not a new
financial formula. Every gridline is labeled. Remove per-point markers, legends
and explanatory footer; keep reference/selected markers and an info sheet.
7H/14H/30H are local viewing windows on either side of the reference date;
All preserves the existing complete backend horizon. They do not rebase history,
change assumptions or send mutations. Minimum/date and exact daily changes come
from the backend. First anchor day has no previous-day comparison; reference-day
change is labeled partial through as_of. Annotate only available confirmed schedule
sources at forecast extrema; do not infer salary/categories or generate a
statistical uncertainty band without calibrated evidence.

2026-11-04 report refinement (user direction): prioritize selected-month income,
expense and net cashflow below the closing balance, then the six-month trend.
Use maroon versus warm-gray bars with a common exact maximum, selected-column
highlight, exact selected labels, clear disabled month navigation and48px targets.
Hide only zero fractional currency digits. Label synthetic preview data explicitly;
never infer that real round-number balances are examples. Net is deterministic
period income minus expense, not a new baseline or ledger mutation.

2026-11-04 report bar preference: user prefers the earlier slim maroon/rose
style.9px bars replace20px maroon/gray bars; bold/underlined month replaces
filled selection columns. Keep shared scale, exact labels and net summary.


2026-11-04 user-supplied full projection-page composition: left-aligned maroon
header, selected value above chart, right-hand Y labels, joined range control and
signed compact schedule list; real page screenshot must include bottom content.
Keep established Geist font rather than adding an external font dependency.
Default14-day view means up to14 total daily points centered at the reference;
7/30 are equivalent local windows. Without historical points, show the requested
number of future days. Full horizon and original30d/3m/6m/12m computation choices
remain available separately. This supersedes the earlier per-side window default.
The sample HTML's uncertainty band is visual reference data, not evidence of a
calibrated model. Do not claim that decorative shading is an uncertainty range.


2026-11-04 supplied projection-details image: use paired facts, conditional-status
card, assumption bullets, compact full-width daily table and labeled outlined
simulation fields with Rp placeholders. Remove repeated raw identifiers from the
schedule display while retaining real source/date/uncertainty and due-item review.
Formatting is exact: zero decimals hidden, nonzero cents retained, zero daily
inflow/outflow shown as dash; no recalculated forecasts in Flutter. Explicit grouped
IDR inputs are normalized reversibly to canonical strings; placeholders are not
prefilled amounts. Unknown risk still says it cannot be concluded. No research
finding, calibrated uncertainty or new financial assumption is implied by the UI.


2026-11-04 assistant appendix slice (engineering defaults): use a bounded,
deterministic Indonesian query router for read-only financial questions. Keep
transaction extraction behind existing provider/schema/review/confirm boundaries.
No new SDK, provider call, model, financial policy or writable AI tool is added.
Default calendar forecast covers through next month-end; explicit supported
horizons use existing calendar rules. Purchases require a future date; monthly
reductions require explicit source selection and never infer the schedule, even
when only one exists. Ask for complete restatement on ambiguous details rather
than introducing persistent conversational financial assumptions. Store answer
text in existing owner chat history and label old financial revisions in Flutter.
These choices implement the appendix flows with clarification; they are not NLP
accuracy, device UAT, usability or research-success findings.

2026-11-04 lightweight release: user approved replacing shadcn with native Flutter
components while retaining the current maroon/white composition and Geist typeface.
This supersedes the earlier shadcn implementation preference. Keep only the five
used normal font weights with their matching OFL license; do not fork a UI package
to remove its country/unused-font assets. Dashboard/planning independent reads may
overlap, but owner/session and financial-revision checks remain authoritative.
Conversation selection gains an optional latest-only read with a marker-based
legacy fallback. Build split-ABI releases and use ARM64 for the conventional
`build/releases/hebat-release.apk`; retain separately named ARM32/x86_64 artifacts.
Version/signing configuration stay unchanged. User explicitly requested no tests
for this slice; compilation/archive inspection do not establish functional,
visual or performance acceptance. No hosted-backend rollout is included.


2026-11-04 RQ2 user-approved functional scope: short clarification replaces full
restatement for purchase dates and reduction schedule selection. Store a bounded
query_context in existing assistant message JSONB, scoped by authenticated owner
and active conversation. Only the latest pending assistant clarification applies;
30-minute expiry is an engineering default. Cancel/new questions clear context;
invalid replies retain the original question and fixed expiry. Context stores user
scenario inputs, never authoritative balances. Recompute from current confirmed
state and revalidate schedules/dates on every answer; explicit revision conflicts
still require refresh. No automatic ledger, schedule or push write is introduced.
No new endpoint/schema migration/provider/model is required. Fake fixture support
for the original freelance task remains synthetic evidence, not NLP evaluation.
# Financial explanation slice — 5 November 2026

User approved minimum financial context to existing providers with renewed
participant consent. Engineering default: model selects validated evidence IDs;
backend renders claims. No new risk score, probability or financial policy.

2026-11-11 structured assistant display: user selected the Terstruktur mockup.
Use a conclusion, comparison for simulations, explanation, optional next step and
collapsed calculation basis. Engineering default: additive versioned display data
in existing message provider_metadata, with the original content retained for older
clients/history. The backend builds display values from the same confirmed snapshot;
Flutter does no financial arithmetic or financial-prose extraction. Data-incomplete,
missing-threshold and current/forecast-breach cases remain distinct. This changes
presentation, not financial policy, model routing, provider data, or confirmation.

2026-11-11 Transactions UI: user selected the Ringkasan Bulanan mockup and
authorized implementation. The Transaksi destination opens a monthly cashflow
summary, collapsible expense categories and compact records. Engineering default:
reuse the existing transaction-report snapshot at the same financial revision as
the parent ledger state. Never compute totals from the latest20 visible records.
Retain the complete paginated list, detailed report/chart and explicit transaction
review/confirmation. If the monthly report fails or its revision differs, hide its
totals and offer reload/full list while keeping manual entry available from a valid
ledger snapshot. No endpoint, financial rule or provider/deployment choice changed.

2026-11-11 ambient balance warning: user approved a persistent soft-red banner by
the recorded balance, a warning color treatment and a bell badge. Render current
risk only from the confirmed backend current_below_safe flag with a known threshold;
do not calculate a client shortfall or introduce a near-threshold policy. The bell
dot means active/reviewable warnings, not unread messages or a delivery count. Use
matching-revision backend warning episodes, with current dashboard risk as a fallback
if the warning service is unavailable. Hide stale emphasis while refreshing or
after a failed financial reload. Refresh visible ledger pages on app resume only
when no edit/review/pending operation is active. Push permission/preferences and
FCM delivery policy remain unchanged; visual warnings never depend on push or AI.


2026-11-11 projection and transaction review UI: user approved the two mockups.
Keep horizons visible, use a compact future chart with a date-aligned baseline
comparison for simulations, and disclose basis/daily details separately. Existing
history/zoom remains available. Only backend snapshots determine risk, minima,
thresholds and deltas; canceling simulation changes display state only. Manual and
assistant reviews share amount-first details with classification visible before
final confirmation. Exact positive IDR grouping normalization is shared input
formatting, not financial calculation. Retain draft PATCH review then separate
confirm, revision/idempotency guards and dedicated delete/opening-anchor paths.
Engineering choice: source disclosure says Pesan Asisten because existing draft
message_id identifies the assistant reply; do not invent an original-user link.
No financial policy, external provider, data-sharing or release decision changed.

2026-12-01 appendix UI refresh: user requested improved application design and
screenshots. Engineering presentation choices: retain maroon identity with a
plum gradient, green income/rose expense cards, compact headers and 14px input
corners. Dashboard shortcuts invoke existing schedule/anchor/warning navigation;
monthly totals use the existing exact backend report. No financial rule, consent,
classification, provider or release choice changes. Screenshot capture uses only
DesignLedgerRepository fixtures. These are proposed design improvements for user
review, not a research finding or participant acceptance.
