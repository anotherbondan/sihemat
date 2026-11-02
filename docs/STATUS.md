# Status implementasi

Updated: 2026-11-01

## Current
- 2026-11-02 UI recovery in progress: active planning now exposes scenario inputs
  and scenario results; warning preferences expose editable push/type controls;
  transaction form exposes errors. Planning tab selection restored locally.
  Full shell redesign and pilot roadmap are NOT complete. Current Flutter suite
  has failures in UI flows; historical passing counts below do not validate this
  checkout. Android SpeechRecognizer and its Dart bridge are present in current
  source (the historical M6 absence statement below is outdated).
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
- M6 non-UI local readiness implemented: synthetic FakeLlm evaluator, shared
  schema/domain validation and isolated in-process Decimal reservation guard.
  See [M6_RESULTS](M6_RESULTS.md). Fake adapters remain default and the only
  supported settings; no paid calls. Cross-process cost persistence/live caps,
  credentials/routing/privacy and actual model evaluation remain gates.
- Android SpeechRecognizer described in the task context is absent in this
  checkout; voice_transcript remains rejected. No voice or Flutter design changes.
  M6 live/voice and M7 deployment remain incomplete.
  Full MVP deadline 31 Oct 2026 23:59 WIB; seven-day study follows accepted delivery.

## Evidence
M6 readiness (1 Nov 2026): Ruff lint/50-file format, runtime OpenAPI parity,
synthetic evaluator N01-N10, root preparation/diff checks PASS. Backend117 passed/
55 skipped without integration;166 passed/6 Auth Emulator tests skipped with real
local PostgreSQL/Redis. Flutter analysis clean and43 tests PASS; mobile untouched.
Exact commands, failures corrected, and live/privacy/deployment gates: M6_RESULTS.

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
M6 durable cross-process cost reservation/reconciliation with provider stubs;
then configured credentials/authorization plus routing/privacy/rates evidence
before live model/STT/FCM evaluation. Voice, persistent device rebind and real
OS delivery remain separate acceptance work. Local M6 checks: M6_RESULTS.
M1 live verification awaits private Firebase/OAuth configuration and pilot identities;
it remains a separate outstanding gate.

## Open decisions
User plan confirms D02 Firebase, D03 selected model/US$5/no fallback, D04 Android
SpeechRecognizer/id-ID/55s, D05 Railway/US$5 target/US$10 ceiling, D07 warning policy, D09 research
owner and D15 deadline/team. Still pending: provider routing/privacy evidence,
credentials, release checks and separate research-material retention/contact review.
D12 optional widget remains open. Defaults D06/D08/D11/D13/D14/D16
boleh membantu local work tetapi bukan keputusan produk yang disahkan laporan.

Setup commands: [backend](../backend/README.md), [mobile](../mobile/README.md).
