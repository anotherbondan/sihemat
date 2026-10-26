# Status implementasi

Updated: 2026-10-26

## Current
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
  confirmed schedules are now in M4, warning preferences remain M5. Onboarding remains incomplete.
- M4 confirmed schedules, partial realization, calendar projections and read-only
  simulations implemented; local verification in M4_RESULTS. D07 pure predicates
  exist; persisted warning lifecycle remains M5.
- M3 local fake text drafts, user correction/review/atomic confirmation, confirmed
  source/classification metadata and owner-scoped assistant history/deletion verified.
  Insight uses fresh deterministic backend data; live NLP/model evaluation remains M6.
- M5a persisted current/forecast/deterioration warning episodes and authenticated
  refresh implemented; confirmed financial writes reconcile atomically. Evidence:
  [M5_RESULTS](M5_RESULTS.md). M5 remains partial: preferences/device state,
  outbox/dispatch, worker/scheduler and Flutter warning UI are absent.
- M6-M7 unimplemented: no live AI/voice or deployment.
  Full MVP deadline 31 Oct 2026 23:59 WIB; seven-day study follows accepted delivery.

## Evidence
Backend latest M5a: Ruff lint/39-file format and runtime v0.2 OpenAPI parity pass;
82 tests pass with real PostgreSQL/Redis,6 Auth Emulator tests skipped (not rerun).
Prior83-test M3 evidence included Firebase Auth Emulator. Migration005 applied;
repeat no-op; M2/M4 receipt semantics remain compatible. Calendar, allocation,
concurrency/ownership, atomic confirmation, history deletion and simulation checks pass.
Flutter:40 unit/widget tests pass; the Android schedule -> projection -> partial
realization -> simulation -> two-account flow passes. Exact checks/build details
are recorded in [M4_RESULTS](M4_RESULTS.md). M3 fake assistant, history/deletion and
two-account Android evidence is recorded in [M3_RESULTS](M3_RESULTS.md).
Local DB uses15433 to preserve another project's15432; set POSTGRES_PORT for API/checks.
M2 evidence remains [M2_RESULTS](M2_RESULTS.md), M1 auth restoration evidence remains
[M1_RESULTS](M1_RESULTS.md), M0 evidence remains [M0_RESULTS](M0_RESULTS.md).
No paid calls; external balances/privacy settings not inspected. Debug/emulator
results do not establish participant readiness, iOS validation or research success.

## Next slice
M5b preferences/device state and durable outbox with fake push first; latest-state
eligibility, quiet hours/cooldown, worker schedule and Flutter flow remain M5 gates.
M6 live model/provider evaluation, privacy/budget guards and voice remain separate gates.
M1 live verification awaits private Firebase/OAuth configuration and pilot identities;
it remains a separate outstanding gate.

## Open decisions
User plan confirms D02 Firebase, D03 selected model/US$5/no fallback, D04 Google
STT/US$1/55s, D05 Railway/US$5 target/US$10 ceiling, D07 warning policy, D09 research
owner and D15 deadline/team. Still pending: provider routing/privacy evidence,
credentials, release checks and separate research-material retention/contact review.
D12 optional widget remains open. Defaults D06/D08/D11/D13/D14/D16
boleh membantu local work tetapi bukan keputusan produk yang disahkan laporan.

Setup commands: [backend](../backend/README.md), [mobile](../mobile/README.md).
