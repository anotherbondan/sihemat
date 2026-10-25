# Status implementasi

Updated: 2026-10-25

## Current
- M0 backend health API, validated settings and fake provider interfaces implemented;
  uv.lock and Python pin supplied. Real PostgreSQL/Redis probes; no domain data.
- Flutter Android/iOS scaffolds, Indonesian health screen, interchangeable mock/HTTP
  repositories and locked packages implemented. Android debug build and real
  emulator-to-backend integration pass. M0 local Android baseline verified.
- Local PostgreSQL 17.11 (127.0.0.1:15432) and Redis 7.4.11 (127.0.0.1:6379)
  healthy, image digests pinned; volumes preserved.
- Real application CI added; hosted execution not yet observed. M1-M7 not started:
  no authentication, migrations, financial features, worker or live provider/deployment.
- Full MVP target remains 31 Oct 2026 23:59 WIB; seven-day study after acceptance.
  No participant readiness or signed release claimed; iOS build requires macOS.

## Evidence
Backend: 21 tests pass including 3 real-infrastructure tests, also after fresh
frozen install; Ruff lint/format and runtime health OpenAPI parity pass. Real HTTP
live/ready both 200. Flutter: analysis, format, 8 tests and 1 real emulator test pass.
Android debug APK built. Hosted CI and iOS/physical-device checks not run. Preparation:
37 paths, 12 financial references, 10 NLP shapes and 6 secret/inventory tests pass.
Docker Engine started; Android licenses accepted. Isolated headless API 36.1 AVD
uses Command-line Tools 22.0, SwiftShader and no snapshots; original AVD preserved.
Exact commands/build/device outcomes recorded in [M0_RESULTS](M0_RESULTS.md).
Historical audit remains [SETUP_AUDIT](SETUP_AUDIT.md); it predates this implementation.
No paid calls; external billing balances/privacy settings not inspected.

## Next slice
M1 Firebase verification/ownership and Google sign-in. M0 iOS build remains blocked
on macOS/Xcode. No temporary auth bypass in health baseline.

## Open decisions
User plan confirms D02 Firebase, D03 selected model/US$5/no fallback, D04 Google
STT/US$1/55s, D05 Railway/US$5 target/US$10 ceiling, D07 warning policy, D09 research
owner and D15 deadline/team. Still pending: provider routing/privacy evidence,
credentials, release checks and separate research-material retention/contact review.
D12 optional widget remains open. Defaults D06/D08/D11/D13/D14/D16
boleh membantu local work tetapi bukan keputusan produk yang disahkan laporan.

Setup commands: [backend](../backend/README.md), [mobile](../mobile/README.md).
