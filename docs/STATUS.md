# Status implementasi

Updated: 2026-10-25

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
- M2-M7 unimplemented: no ledger, forecast, AI/voice, warnings, worker or deployment.
  Full MVP deadline 31 Oct 2026 23:59 WIB; seven-day study follows accepted delivery.

## Evidence
Backend: frozen sync, Ruff lint/23-file format, runtime v0.2 OpenAPI parity and
53 tests pass with real PostgreSQL/Redis + Firebase Auth Emulator. Public migration
001 applied; repeat no-op; test rollback/drift/concurrency/isolation checks pass.
Flutter: locked install, analysis and 23 unit/widget tests pass; one Android
emulator auth integration passes. Normal debug APK rebuilt and installed afterward.
Exact commands, SHA256, compatibility corrections and incomplete checks are in
[M1_RESULTS](M1_RESULTS.md); M0 evidence remains [M0_RESULTS](M0_RESULTS.md).
No paid calls; external balances/privacy settings not inspected. Debug/emulator
results do not establish participant readiness, iOS validation or research success.

## Next slice
M2 manual transaction -> dashboard: onboarding/opening anchor, exact ledger,
idempotency/edit/delete and reconciliation. M1 live verification awaits private
Firebase/OAuth configuration and pilot identities; can proceed alongside M2.

## Open decisions
User plan confirms D02 Firebase, D03 selected model/US$5/no fallback, D04 Google
STT/US$1/55s, D05 Railway/US$5 target/US$10 ceiling, D07 warning policy, D09 research
owner and D15 deadline/team. Still pending: provider routing/privacy evidence,
credentials, release checks and separate research-material retention/contact review.
D12 optional widget remains open. Defaults D06/D08/D11/D13/D14/D16
boleh membantu local work tetapi bukan keputusan produk yang disahkan laporan.

Setup commands: [backend](../backend/README.md), [mobile](../mobile/README.md).
