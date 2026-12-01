# Status implementasi

Updated: 2026-12-01

## Current
- Appendix UI refresh1 Dec: shared maroon palette, shorter headers, rounded
  inputs, amount-first dashboard, green/rose cashflow cards and existing-action
  shortcuts; monthly totals grouped in one card. Scoped analyzer clean;35 focused
  widget checks PASS using standalone Flutter tester (standard runner blocked by
  sandbox loopback). Synthetic actual-widget screenshots captured and inspected.
  No APK build, backend change, deployment or physical-device acceptance.
  Evidence: [APPENDIX_UI_RESULTS_2026-12-01](APPENDIX_UI_RESULTS_2026-12-01.md).
- Transaction icons11 Nov: mockup category symbols now appear in monthly/full
  records, with green income and maroon expense backgrounds; Transaksi navigation
  uses two-way arrows.19 focused/capture tests PASS, analyzer clean; actual Flutter
  synthetic screenshot inspected. No APK rebuild or deployment. Evidence:
  [TRANSACTION_ICONS_RESULTS_2026-11-11](TRANSACTION_ICONS_RESULTS_2026-11-11.md).
- Projection/review redesign11 Nov: approved mockups implemented with persistent
  horizons, shared-scale simulation comparison, visible minimum/threshold and
  separate calculation/date disclosures. Manual/assistant review share amount-first
  rows and explicit classification; correction and final save remain separate.
  164 Flutter tests PASS; final5 focused PASS, analyzer clean; synthetic captures
  inspected. No backend change, APK
  rebuild, deployment or physical-device acceptance. Evidence:
  [PROJECTION_REVIEW_RESULTS_2026-11-11](PROJECTION_REVIEW_RESULTS_2026-11-11.md).
- Ambient warning11 Nov: below-threshold dashboard now shows a persistent
  soft-red banner, balance color treatment and active-warning bell dot. Backend
  risk/revisions remain authoritative; resume refresh preserves edits.159 Flutter
  tests PASS, analyzer clean; warning/recovery captures inspected with synthetic push-denied data.
  No backend/FCM change, APK rebuild, deployment or live delivery verification.
  Evidence: [AMBIENT_WARNING_RESULTS_2026-11-11](AMBIENT_WARNING_RESULTS_2026-11-11.md).
- Monthly Transactions11 Nov: selected monthly summary is now the default
  Transaksi destination, with exact backend totals, collapsible categories and
  compact expandable records. Full list/report, explicit review and manual entry
  during report failure retained.150 Flutter tests PASS; final25 focused checks
  PASS, analyzer clean; synthetic UI captures inspected. No backend change,
  APK rebuild, rollout or device acceptance.
  Evidence: [MONTHLY_TRANSACTIONS_RESULTS_2026-11-11](MONTHLY_TRANSACTIONS_RESULTS_2026-11-11.md).
- Structured assistant11 Nov: selected Terstruktur display implemented for new
  summaries/categories/projections/simulations, with comparison, collapsed basis,
  literal backend values and legacy fallback.308 backend tests PASS (75 DB/emulator
  skipped);143 Flutter tests PASS; analyzer and runtime OpenAPI parity clean.
  No migration, live provider, rollout, APK rebuild or device acceptance.
  Evidence: [STRUCTURED_ASSISTANT_RESULTS_2026-11-11](STRUCTURED_ASSISTANT_RESULTS_2026-11-11.md).
- Schedule repair11 Nov: schedule amounts normalize to the existing exact-money
  API contract, invalid fields remain editable, and edit/review opens at the top.
  Removed obsolete To Be Soon labels.138 Flutter tests PASS (14 focused schedule
  tests); full-mobile analyzer clean. No backend change, APK rebuild, deployment or device acceptance.
  Evidence: [SCHEDULE_FIX_RESULTS_2026-11-11](SCHEDULE_FIX_RESULTS_2026-11-11.md).
- Financial explanations5 Nov: evidence selection, minimal computed snapshots,
  deterministic fallback, renewed consent and synthetic evaluator implemented.
  Commit14e8a95 deployed: API/worker/one Beat SUCCESS /1 RUNNING each;
  HTTPS/auth smoke and hosted OpenAPI parity PASS.299 backend tests passed before
  final evaluator addition; final focused49 PASS. Local DB integration blocked;
  no live-model/device accuracy claim. [Evidence](FINANCIAL_REASONING_RESULTS_2026-11-05.md).
- Indonesian chat rollout5 Nov: application commit2856887 deployed to existing
  hebat-uat production API/worker/one Beat, each SUCCESS /1 RUNNING. API migration
  no-op and startup logs checked; PostgreSQL/Redis unchanged. No tests/smoke rerun
  per user instruction. Evidence: [rollout](INDONESIAN_RAILWAY_RESULTS_2026-11-05.md).
- Indonesian chat context5 Nov: student vocabulary, versioned HEBAT extraction
  prompt/examples and informal intent routing implemented locally.289 backend
  tests PASS,75 DB/emulator tests skipped; scoped Ruff and OpenAPI parity PASS.
  No live accuracy claim/provider call/deployment/APK. Evidence:
  [INDONESIAN_LANGUAGE_RESULTS_2026-11-05](INDONESIAN_LANGUAGE_RESULTS_2026-11-05.md).
- Chat polish APK rebuild4 Nov: split release PASS (Gradle47.4s), main
  build/releases/hebat-release.apk ARM64,21255550 bytes, signature v2 verified;
  version0.1.2/code2003 retained. Dated chat ABI copies/checksums saved.
  No device installation/backend deployment. Evidence:
  [CHAT_ROOM_POLISH_RESULTS_2026-11-04](CHAT_ROOM_POLISH_RESULTS_2026-11-04.md).
- Chat room polish4 Nov: confirmed/expired draft cards hidden, assistant heading/
  paragraph/bold formatting and newest-answer anchor replace unconditional top
  scroll; review/form focus retained.133 Flutter tests PASS; analyzer clean.
  No APK/deployment/device acceptance. Evidence:
  [CHAT_ROOM_POLISH_RESULTS_2026-11-04](CHAT_ROOM_POLISH_RESULTS_2026-11-04.md).
- RQ2 Railway rollout4 Nov: API b153bde5, worker4b9cb7da and one Beat b0ea288b
  SUCCESS /1 RUNNING each in hebat-uat production. Stopped old Beat first;
  PostgreSQL/Redis unchanged. API migrations no-op; hosted health/dependency/auth
  smoke and exact OpenAPI parity PASS. Manual backup refused (Pro required).
  No provider/account/device UAT; matching RQ2 APK already built.
  Evidence: [RQ2_RAILWAY_RESULTS_2026-11-04](RQ2_RAILWAY_RESULTS_2026-11-04.md).
- RQ2 signed Android rebuild4 Nov: split release build PASS (Gradle101.5s), existing
  participant config/signer retained. Main build/releases/hebat-release.apk is
  ARM64,21124478 bytes; signature v2 verified; aapt reports0.1.2/versionCode2003.
  Dated rq2 ARM64/ARM32/x86_64 copies and checksums retained. No device installation
  or backend deployment; short clarification needs matching backend rollout.
  Evidence: [RQ2_FUNCTIONAL_RESULTS](RQ2_FUNCTIONAL_RESULTS.md).
- RQ2 functional follow-up4 Nov: persisted owner/conversation-scoped simulation
  clarification accepts short date/source replies (30-minute expiry), recomputes
  confirmed financial state and shows baseline/scenario calendar month ends.
  Standalone warning pages refresh on OS resume; Material capture references and
  legacy conversation pagination fixture repaired.240 backend tests PASS
  (75 DB/emulator cases deselected),129 Flutter tests PASS, analyzer/OpenAPI/scoped
  Ruff clean. No migration/live provider/APK/deployment/device acceptance.
  Evidence: [RQ2_FUNCTIONAL_RESULTS](RQ2_FUNCTIONAL_RESULTS.md).
- Lightweight release4 Nov: replaced shadcn with Material/local Geist fonts;
  independent reads overlap, chat history builds lazily and active chat reloads
  directly. Added owner-filtered latest-only conversation read with legacy fallback.
  Split release build succeeded; main `build/releases/hebat-release.apk` is ARM64,
  21,124,478 bytes (66.30% below prior universal APK); ARM32/x86_64 copies included.
  APK archive has no shadcn/country_flags assets. Tests/analyzer/UAT not run per user;
  no backend deployment. Evidence: [LIGHTWEIGHT_RELEASE_2026-11-04](LIGHTWEIGHT_RELEASE_2026-11-04.md).
- Release rebuild4 Nov 18:57 WIB at `2d550ab`: user-requested build only,
  without formatter, analyzer or test reruns. From mobile, JDK21:
  `flutter build apk --release --dart-define-from-file=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/mobile-release.json`
  PASS (Gradle26.5s). Existing config/signer and version0.1.2+3 retained.
  Copied to `build/releases/hebat-release.apk` (62,680,872 bytes), with adjacent
  SHA-256: `9d421eef7282f26b786da20c82caa11980b760c1fb3e6cff7139b626fb214270`.
  No device installation/backend deployment; hosted compatibility/device UAT next.
- Merge/release rebuild4 Nov: main fast-forwarded to5bcdafd; retained incoming
  status and local3 Nov release evidence. Signed0.1.2+3 APK rebuilt with existing
  production config/signer. Format/analysis clean;125 Flutter tests PASS; signature,
  metadata and checksum verified. Artifact: `build/releases/hebat-0.1.2-20261104-ui.apk`.
  No deployment/device installation; hosted report/projection compatibility and
  physical UAT remain. Evidence: [ANDROID_UI_REBUILD_2026-11-04](ANDROID_UI_REBUILD_2026-11-04.md).
- Projection details reference4 Nov: conditional status card, paired facts,
  assumption bullets, compact daily table and signed schedules; consistent period/
  simulation inputs and paired footer. Exact grouped IDR entry, no prefilled facts.
  Final43 focused Flutter/capture tests PASS; scoped9-target analysis and12-file
  format clean. Expanded combined screenshot inspected; no APK/deployment.
  Evidence: [PROJECTION_DETAILS_RESULTS_2026-11-04](PROJECTION_DETAILS_RESULTS_2026-11-04.md).
- Projection page reference4 Nov: actual page now follows the supplied composition,
  including maroon header/back, selected value first, right Y labels, joined
  range control and signed schedule list. Basis/settings/simulation retained
  below.26 focused Flutter/capture tests PASS; scoped analysis/format clean.
  Real app widgets captured top, bottom and full height using synthetic data;
  expanded details/table (both scroll positions), period and simulation captured
  on follow-up;1 capture test passes, without production behavior changes.
  whole-mobile analysis still has4 unrelated report-test errors. No APK/deployment.
  Evidence: [PROJECTION_PAGE_RESULTS_2026-11-04](PROJECTION_PAGE_RESULTS_2026-11-04.md).
- Report bar follow-up4 Nov: user-selected9px maroon/rose bars and subtle selected
  month underline replace thick gray styling; scale, net summary and accessibility
  retained.7 focused tests PASS; preview refreshed. No APK/deployment. Evidence:
  [TRANSACTION_REPORT_RESULTS_2026-11-04](TRANSACTION_REPORT_RESULTS_2026-11-04.md).
- Report refinement4 Nov: selected-month summary and deterministic net cashflow
  precede the trend;20px bars/shared scale/highlight, maroon/warm-gray contrast,
  sample badge,48px controls, zero-cent formatting and extra bottom spacing.
  122 Flutter tests and18 focused backend tests PASS (4 DB tests skipped);
  analyzer/scoped lint clean. Updated synthetic screenshots; no APK/deployment.
  Evidence: [TRANSACTION_REPORT_RESULTS_2026-11-04](TRANSACTION_REPORT_RESULTS_2026-11-04.md).
- Projection polish4 Nov: dynamic Y range, one maroon solid-history/dashed-future
  line, labeled axes/reference, exact backend minimum/date/daily-change metadata,
  view-window controls, scrub tooltip and schedule context.19 focused Flutter
  checks and17 backend tests PASS (11 integration skipped); scoped analysis clean.
  Whole-mobile analysis has4 unrelated in-progress transaction-report test errors.
  Two synthetic previews inspected; no APK/deployment. Evidence:
  [PROJECTION_POLISH_RESULTS_2026-11-04](PROJECTION_POLISH_RESULTS_2026-11-04.md).
- Transaction report4 Nov: Transactions now has a monthly report with theme-colored
  six-month cashflow chart, exact totals/closing balance and recent records.
  Read-only authenticated backend snapshot; missing pre-anchor history stays null.
  Final118 Flutter tests and17 focused backend tests PASS (4 DB tests skipped);
  analysis and scoped lint/format clean. No APK/deployment; hosted route pending.
  Evidence: [TRANSACTION_REPORT_RESULTS_2026-11-04](TRANSACTION_REPORT_RESULTS_2026-11-04.md).
- Connected chart4 Nov: brick-red history and green projection in one line,
  matching calendar horizons and capped by the opening anchor. Exact backend
  daily history shares the forecast snapshot; scenarios preserve actual history.
  18 focused Flutter/capture tests and17 backend tests PASS (11 integration
  skipped); analysis/format/lint clean. Synthetic preview inspected; no APK or
  deployment. Evidence: [PROJECTION_HISTORY_RESULTS_2026-11-04](PROJECTION_HISTORY_RESULTS_2026-11-04.md).
- Input design4 Nov: shared external labels, white fields, thin6px outlines,
  brick-red focus and aligned calendar controls, following the supplied reference.
  All application text inputs migrated; helpers/errors/confirmation preserved.
  113 Flutter tests and final52 focused tests PASS; analysis/format clean.
  Synthetic screenshot delivered; no APK rebuild. Evidence:
  [INPUT_DESIGN_RESULTS_2026-11-04](INPUT_DESIGN_RESULTS_2026-11-04.md).
- Projection fixes4 Nov: hide obsolete baseline/scenario during refresh and
  simulation failure; stopped schedules render safely. Reference balance/time and
  unresolved-item exclusions now visible.16 focused Flutter tests and5 existing
  backend arithmetic tests pass (6 DB tests skipped). No financial formula change,
  APK/deployment or live-number verification. Evidence:
  [PROJECTION_FIX_RESULTS_2026-11-04](PROJECTION_FIX_RESULTS_2026-11-04.md).
- Signed UI APK rebuild3 Nov: latest UI built as0.1.2+3 using the existing release
  signer and production config. Analysis clean,110 tests pass, APK signature and
  metadata verified. Artifact: `build/releases/hebat-0.1.2-20261103-ui.apk`.
  No installation/deployment; device UAT next. Evidence:
  [ANDROID_UI_REBUILD_2026-11-03](ANDROID_UI_REBUILD_2026-11-03.md).
- Calendar/clock/skeleton UI3 Nov: all editable date fields use calendars;
  timestamps use calendar plus24-hour dial, with text-entry paths removed.
  Unknown draft times remain empty when clock selection is cancelled. Jadwal has
  a To Be Soon marker; existing functionality retained. Loading indicators are
  static skeleton placeholders.110 tests pass, final20 focused tests and17-screen
  synthetic capture pass; analyzer clean. Evidence:
  [CALENDAR_SKELETON_RESULTS](CALENDAR_SKELETON_RESULTS.md). Device UAT remains next.
- Merge reconciliation3 Nov: retained incoming UI/palette evidence and local
  OpenRouter/fallback evidence; resolved the single STATUS conflict without
  changing application code. Git conflict/whitespace and preparation checks PASS.
  Flutter strict dependency check blocked: installed SDK3.35.7 versus CI/lockfile
  SDK3.44.0; analysis/tests not run for this merge. Lockfile preserved. The recorded
  APK0.1.2+3 predates the merged UI; no new build/deployment in this merge slice.
- Palette follow-up3 Nov: sampled the user's solid red reference as #641F2D.
  Applied to shared primary/focus/chart/navigation and coordinated header/card
  shades; white pages and existing behavior preserved. See the palette follow-up
  in [UI_MODERN_RESULTS_2026-11-03](UI_MODERN_RESULTS_2026-11-03.md).
- Reference UI redesign3 Nov: white/brick-red visual language, gradient headers,
  rounded white sheets, prominent balances, compact transaction tiles and softer
  form controls. Existing features and explicit confirmations preserved.106 Flutter
  tests pass; analysis/format clean.14 synthetic phone screenshots include both
  review states. APK/device review remains next. Evidence:
  [UI_MODERN_RESULTS_2026-11-03](UI_MODERN_RESULTS_2026-11-03.md).
- UI audit3 Nov: all12 screenshots inspected and re-rendered. Fixed technical
  schedule dumps, warning navigation/header duplication, profile debug clutter,
  date formatting, money prefills, form density and consent/connection hierarchy.
 106 tests pass; small-phone/large-text and explicit-confirmation guards retained.
  APK/device review remains next. Evidence: [UI_AUDIT_FIXES_2026-11-03](UI_AUDIT_FIXES_2026-11-03.md).
- Assistant composer3 Nov: reference-inspired pill input and circular brick-red
  send action. Supports multiline text and keyboard insets; empty input is disabled
  and Enter never auto-sends.101 tests and synthetic preview capture pass. See
  [ASSISTANT_CHAT_UI_RESULTS](ASSISTANT_CHAT_UI_RESULTS.md).
- shadcn UI3 Nov: Zinc/Geist styling with user-requested brick-red primary
  (#A34832) restored in both shadcn and native controls, including focus rings.
  shadcn_flutter0.0.53, real shadcn shared cards/panels and primary
  financial/assistant/planning buttons implemented.101 Flutter tests pass; four
  synthetic390px phone views rendered/inspected. APK not rebuilt. Evidence:
  [SHADCN_UI_RESULTS](SHADCN_UI_RESULTS.md).
- Projection chart UI3 Nov: baseline/scenario now emphasize a tappable daily
  balance line with a zero reference and exact date/value selection. Metrics/table
  stay under details; incomplete-data warnings remain visible. No new dependency
  or financial calculation. Evidence: [PROJECTION_CHART_RESULTS](PROJECTION_CHART_RESULTS.md).
- Assistant direct-chat UI3 Nov: opens the latest conversation automatically;
  empty accounts can type immediately, with lazy creation on explicit Send.
  Picker/title/new-conversation controls removed; existing histories retained.
  Verification and limits: [ASSISTANT_CHAT_UI_RESULTS](ASSISTANT_CHAT_UI_RESULTS.md).
- Opening-balance UI3 Nov: clearer Rp amount/number keyboard and optional safe
  balance section; account-zone calendar and review show dates without a clock.
  Existing timestamp precision/cutoff and explicit confirmation are preserved.
  Format/analysis and88 Flutter tests pass; no device/release rebuild yet.
  Evidence: [OPENING_BALANCE_UI_RESULTS](OPENING_BALANCE_UI_RESULTS.md).
- OpenRouter diagnosis/fix + user-selected fallback (3 Nov): account Google ZDR,
  Gemini schema compilation/types and live Proposal wrapper validation issues
  isolated and corrected. APK0.1.2+3 signed/installed preserving data; fresh
  notice accepted by user; physical live expense draft displayed for review.
  Gemini primary retained; one bounded DeepSeek V4 Flash / DeepInfra ZDR fallback
  enabled and verified with an injected503/real-provider test. Final API/worker/
  one Beat SUCCESS; hosted smoke PASS.195 unit tests,87 targeted real-PostgreSQL
  tests,86 Flutter tests, Ruff/analysis/Railway checks PASS. No agent ledger
  confirmation. Evidence: [OPENROUTER_DIAGNOSIS_2026-11-03](OPENROUTER_DIAGNOSIS_2026-11-03.md).
- User-directed LLM budget-block removal (3 Nov) deployed to Railway: runtime
  total/daily/request caps, legacy disabled flag and provider max-price filter no
  longer block calls; exact usage accounting retained. Ruff,148 non-integration
  tests,22 real-PostgreSQL release-feature tests and Railway checks PASS. New
  API/worker/one Beat SUCCESS; hosted smoke PASS, unchanged schema. One physical
  earlier APK synthetic retest returned unavailable; later diagnosis is above. Manual backup
  attempt refused by Railway's Pro-only restriction. Evidence:
  [BUDGET_BLOCKING_REMOVAL_2026-11-03](BUDGET_BLOCKING_REMOVAL_2026-11-03.md).
- Physical Android live-LLM connectivity check (3 Nov): installed APK0.1.1+2
  reaches authenticated Railway backend; one synthetic assistant message returns
  unavailable, so complete live draft flow FAIL. Actual runtime selects OpenRouter;
  provider contact/billing and failure cause remain unverified (SSH budget
  inspection timed out). No transaction confirmation or deployment. Evidence:
  [LLM_CONNECTIVITY_2026-11-03](LLM_CONNECTIVITY_2026-11-03.md).
- Earlier release rebuild3 Nov: UI compilation repaired, analysis clean and85 Flutter
  tests PASS. Production APK `build/releases/hebat-0.1.1-20261103.apk` built and
  signature/config/checksum verified,52.6MiB, existing registered release signer.
  Hosted HTTPS/dependency/auth smoke PASS; no deployment or device installation
  performed. Exact changes/checks: [ANDROID_RELEASE_2026-11-03](ANDROID_RELEASE_2026-11-03.md).
- Earlier UI review: white pages, widget-style cards and brick-red accents were
  implemented; the newer shadcn direction above supersedes that palette. Work is phone-only.
  Approved Beranda proposal implemented: four bottom destinations, balance/period
  hierarchy, localized setup details, account actions and explicit display timezone.
  Shared white theme and Beranda cards approved. User then authorized Transaksi,
  Asisten and Proyeksi without further approvals. Compact transaction cards/menu,
  fixed add action, conversation/composer panels and conditional projection cards
  implemented; explicit financial confirmations and retry guards preserved.
  Flutter analysis/54 tests pass; all three Android synthetic screens inspected
  via hot reload. This is not backend/live-auth evidence. Latest checks/limits:
  [UI_RESULTS_2026-11-03](UI_RESULTS_2026-11-03.md); earlier review:
  [UI_REVIEW_2026-11-02](UI_REVIEW_2026-11-02.md).
- M0 local backend/Flutter/infra baseline verified; original volumes/AVD preserved.
- M1 local authentication/profile slice implemented: Firebase Admin verification,
  Google/pilot access boundary, project+UID owner filters, transactional migrations.
  Flutter login/profile/logout, Firebase REST exchange/refresh and OS-backed secure
  credential storage. No financial facts are created by profile bootstrap.
- Local Android emulator -> Firebase Auth Emulator -> FastAPI -> real PostgreSQL
  flow passes, including session restoration and two-account logout/switch.
- Firebase/OAuth/Admin and release signing are configured. Earlier physical debug
  Google login and second-account UAT access passed; all verified Google accounts
  were explicitly enabled by the owner on2 Nov. Current release-device login,
  hosted CI and iOS remain unverified. Auth disabled is the local default only;
  participant releases require live Firebase and consent. See UAT_ACCESS_RESULTS.
- M2 ledger-first slice locally verified: confirmed opening/optional safe balance,
  exact manual ledger, durable idempotency, edit/soft delete and reconciled dashboard.
  Flutter review/confirm/retry and two-account Android flow pass. R02 partial;
  confirmed schedules are in M4 and warning preferences in M5b. Financial setup can
  complete locally after explicit confirmations; participant onboarding gates remain open.
- M4 confirmed schedules, partial realization, calendar projections and read-only
  simulations implemented; local verification in M4_RESULTS. D07 pure predicates
  provide the deterministic basis for the persisted M5 lifecycle.
- M3 local fake text drafts, user correction/review/atomic confirmation, confirmed
  source/classification metadata and owner-scoped assistant history/deletion verified.
  Insight uses fresh deterministic backend data; live NLP/model evaluation remains M6.
- M5a/b local fake lifecycle implemented: persisted episodes, opt-in preferences,
  device permission state, durable outbox/cooldown/quiet hours, shared Celery jobs
  with one Beat entry, and Flutter warning review/permission sync. Evidence:
  [M5_RESULTS](M5_RESULTS.md). Native FCM/token binding and a synthetic physical-debug
  push/tap passed on2 Nov; latest release-device and full warning-policy UAT remain.
- M6/M7 provider, voice, consent and lifecycle feature code exists; Railway
  API/worker/one Beat/PostgreSQL/Redis are deployed. Funded synthetic live
  connectivity now passes; full reviewed NLP fixture evaluation, managed backup/
  restore/expiry and full release acceptance remain. Hosting/device baseline:
  RAILWAY_RESULTS and UAT_ACCESS_RESULTS; latest provider evidence is above.

## Evidence
Merge verification (27 Oct 2026): [MERGE_VERIFICATION](MERGE_VERIFICATION.md)
records fresh backend/integration checks separately from the historical M5 results.
Backend latest M5b: Ruff lint/44-file format and runtime v0.2 OpenAPI parity pass;
106 tests pass with real PostgreSQL/Redis + Firebase Auth Emulator, including a real
Celery worker task. Migration006 applied;
repeat no-op; M2/M4 receipt semantics remain compatible. Calendar, allocation,
concurrency/ownership, atomic confirmation, history deletion and simulation checks pass.
Flutter:43 unit/widget tests pass and analysis is clean; the Android schedule -> projection -> partial
realization -> simulation -> two-account flow passes. Exact checks/build details
are recorded in [M4_RESULTS](M4_RESULTS.md). M3 fake assistant, history/deletion and
two-account Android evidence is recorded in [M3_RESULTS](M3_RESULTS.md).
M5 Android grant/warnings/preference confirmation/logout/two-account harness passes;
native revocation after restart and live FCM remain unverified. See M5_RESULTS.
Local DB uses15433 to preserve another project's15432; set POSTGRES_PORT for API/checks.
M2 evidence remains [M2_RESULTS](M2_RESULTS.md), M1 auth restoration evidence remains
[M1_RESULTS](M1_RESULTS.md), M0 evidence remains [M0_RESULTS](M0_RESULTS.md).
No paid calls; external balances/privacy settings not inspected. Debug/emulator
results do not establish participant readiness, iOS validation or research success.

## Next slice
Verify hosted-backend compatibility for the incoming report/projection changes
and review the rebuilt4 Nov signed Android artifact on a physical device.
Complete fresh release Google login and physical-device/two-owner UAT beyond the
verified session restoration/consent/live draft, then complete reviewed live-provider
synthetic evaluation and managed backup restore/expiry rehearsal. Cloud schema is
current; apply007 explicitly only before using current code against an older local
application schema. M6 live/M7 participant acceptance are not complete from hosting
and unit tests alone. No research-completion date or research-success claim is made.

## Decisions and defaults
D02 Firebase, D03 Gemini primary plus user-selected bounded DeepSeek/DeepInfra
ZDR fallback (3 Nov; application budget blocking removed), D04 Android SpeechRecognizer,
D05 Railway targetUS$5/ceilingUS$10, D07 warning policy, D09 research ownership and
D15 Android delivery/study sequence remain confirmed. D23 records engineering
implementation defaults, including conservative budget reservation and DB purge at
completion+29days; it does not approve provider privacy or live prices. The owner
separately confirmed research-material retention on2 Nov. Actual seven-day study
follows accepted delivery.
