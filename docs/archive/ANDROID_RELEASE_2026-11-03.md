> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Release rebuild — 3 November 2026

Artifact: `build/releases/hebat-0.1.1-20261103.apk`,55,134,539 bytes (52.6MiB).
Package `id.ac.ui.hebat`, existing version `0.1.1+2`, release/non-debuggable.
SHA-256: `7c2753e29919fc5cc0234551079b3fc344991728b352bcf75041beb02c3c4ee1`.
An adjacent `.apk.sha256` file records the checksum. The dated copy preserves the
previous2 November artifact. The conventional mobile `app-release.apk` is updated.

Built from `e896f45` plus compilation repairs and the existing lockfile changes.
The initial release script stopped at58 analyzer issues in the latest checkout.
Repairs restore missing native-service/screen imports, login builder delimiters,
profile/warning state flags and money/date review variables. Unreferenced older
duplicate screen builders with unresolved helper references were removed; active
white/card UI and four-section navigation remain. Opening balance again uses the
WIB calendar/time picker. Transaction input keeps the newer calendar/clock controls
and exact decimal normalization; confirmations still create authoritative writes.
The assistant no longer labels the production runtime as a fake local example.

Tests were adjusted for the current screen controls: icon buttons, collapsed
simulation expansion, localized review dates, transaction picker type and login
label. The transaction-date assertion checks the preserved instant across the
explicit+07 offset. No ownership, confirmation or retry check was removed.

## Verification actually run

- `scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json`: public
  configuration checks and `flutter pub get --enforce-lockfile` PASS; initially
  stopped at analyzer failures before building. These were repaired as above.
- From `mobile`, `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub --reporter expanded`: **85 passed**,9 seconds. Includes
  ownership/session isolation, explicit confirm/uncertain retries, negative and
  exact money, WIB/calendar input, simulation and new screen layouts.
- `flutter build apk --release --dart-define-from-file=ROOT/tmp/mobile-release.json`:
  PASS,125.2seconds, Flutter3.35.7/Dart3.9.2. Existing JDK21.0.7.6 selected through
  task-local `GRADLE_OPTS`; no SDK or global Java settings changed.
- Android Build Tools36.1.0 `apksigner verify --verbose --print-certs` PASS; same
  release certificate SHA-256:
  `46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1`.
- `aapt dump badging`: package/version correct, no debuggable flag. Archive checks
  found no signing/Admin/environment files or PEM private keys. All packaged AOT
  app libraries contain the configured Railway production origin.
- `python scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app`:
  HTTPS liveness/readiness, database/cache and unauthenticated profile/ledger401 PASS.
- `git diff --check`: PASS.

Public config retains Firebase `hebat-7647b`, participant mode, FCM on and design
mode off against Railway production. Signing passwords/Admin/OpenRouter material
remain outside Flutter configuration. No backend deployment/migration, account
change or paid model call occurred. The APK has not been installed in this rebuild;
next check is physical-device release Google login, FCM/voice and updated-UI UAT.
