> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Signed UI APK rebuild — 3 November 2026

Rebuilt commit `91891df` with the latest calendar/clock, skeleton and palette UI.
No application source changes. Existing production public configuration and release
key retained; version remains `0.1.2+3`, package `id.ac.ui.hebat`.

Artifact: `build/releases/hebat-0.1.2-20261103-ui.apk`; adjacent SHA-256 file.
SHA-256: `5815e838c581f5093a72e3f4f9f506db6fc980b1a0874003d4b7011693439613`.
Conventional `mobile/build/app/outputs/flutter-apk/app-release.apk` also updated.
Earlier dated release copies preserved.

Checks actually run:

- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json`: PASS with task-local JDK21 and GRADLE_OPTS java.home. Flutter3.44.0 / Dart3.12.0.
- Script public configuration validation and `flutter pub get --enforce-lockfile`: PASS.
- `flutter analyze`: no issues; `flutter test`: 110 passed.
- `flutter build apk --release --dart-define-from-file=ROOT/tmp/mobile-release.json`: PASS, Gradle114.7s, reported59.2MB. Existing Gradle/AGP/Kotlin future-compatibility warnings remain.
- Build Tools36.1.0 `apksigner verify --verbose --print-certs`: PASS, v2 signature, one signer. Certificate SHA-256 `46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1` matches the existing registered release signer.
- `aapt dump badging`: expected package/version, minSdk24, targetSdk36; no application-debuggable flag.

No device installation, backend deployment or live-provider calls performed.
Next slice: physical Android UAT for updated UI and calendar/clock interactions.
