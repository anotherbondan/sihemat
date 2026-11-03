# Status implementasi

Updated: 2026-11-03

## Current
- Dependency CI fix (3 Nov): Android CI now pins Flutter3.44.0/Dart3.12.0,
  matching the local SDK and unchanged lockfile. Local `flutter pub get
  --enforce-lockfile` passes. Follow-up fixes the auth callback syntax and missing
  health-screen import; formatting passes (46 files,0 changed). Auth widget checks
  still expose existing compilation errors elsewhere; earlier passing UI evidence does not verify
  this checkout. Details: [FLUTTER_CI_RESULTS](FLUTTER_CI_RESULTS.md).
- UI review: latest user direction is white pages, in-app widget-style cards and
  brick-red accents; earlier cream direction is superseded. Work is phone-only.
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
- M1 live acceptance incomplete: Firebase/OAuth/Admin/pilot configuration missing;
  real Google chooser, physical Android, release signing, hosted CI and iOS unverified.
  Default auth disabled; participant/production startup still unsupported.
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
  [M5_RESULTS](M5_RESULTS.md). Native gateway supplies no FCM token. Live push,
  persistent device rebind, physical-device/iOS and participant gates remain open.
- M6-M7 unimplemented: no live AI/voice or deployment.
  Full MVP deadline 31 Oct 2026 23:59 WIB; seven-day study follows accepted delivery.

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
