# Status implementasi

Updated: 2026-11-03

## Current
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
- Release rebuild3 Nov: latest UI compilation repaired, analysis clean and85 Flutter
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
  API/worker/one Beat/PostgreSQL/Redis are deployed. Paid Gemini evaluation awaits
  the separately deferred funding; managed backup/restore/expiry and full release
  acceptance remain. Hosting/device baseline: RAILWAY_RESULTS and UAT_ACCESS_RESULTS.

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
Install/test the signed Android client against the hosted API, verify release
Google login and physical-device/two-owner UAT, then complete reviewed live-provider
synthetic evaluation and managed backup restore/expiry rehearsal. Cloud schema is
current; apply007 explicitly only before using current code against an older local
application schema. M6 live/M7 participant acceptance are not complete from hosting
and unit tests alone. No research-completion date or research-success claim is made.

## Decisions and defaults
D02 Firebase, D03 selected model/US$5/no fallback, D04 Android SpeechRecognizer,
D05 Railway targetUS$5/ceilingUS$10, D07 warning policy, D09 research ownership and
D15 Android delivery/study sequence remain confirmed. D23 records engineering
implementation defaults, including conservative budget reservation and DB purge at
completion+29days; it does not approve provider privacy or live prices. The owner
separately confirmed research-material retention on2 Nov. Actual seven-day study
follows accepted delivery.
