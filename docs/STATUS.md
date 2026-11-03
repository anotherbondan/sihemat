# Status implementasi

Updated: 2026-11-03

## Current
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
