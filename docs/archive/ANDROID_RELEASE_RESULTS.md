> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Android release APK — 2 November 2026

This is the historical0.1.0+1 build record. The current release is **0.1.1+2**;
see [UAT access results](UAT_ACCESS_RESULTS.md) for its stable artifact path,
checksum,69-test result and confirmed second-account access. The conventional
`app-release.apk` path now contains the newer build.

Built from `9f14e91` plus the current working tree, preserving existing backend
and mobile lockfile changes. Artifact: `mobile/build/app/outputs/flutter-apk/app-release.apk`.
Version `0.1.0+1`, package `id.ac.ui.hebat`, minimum Android API24, target API36;
universal APK includes arm64-v8a, armeabi-v7a and x86_64. Size:52,952,911 bytes
(50.5 MiB). This release APK has not been installed or exercised on a device.

SHA-256: `2e4d1e7d93378a15991fdb76bd62943df9f11358e7110e44a4c7f91c93cb243f`.
An adjacent `app-release.apk.sha256` file contains the checksum.

The APK uses the existing private release keystore, not the Android debug signer.
`apksigner verify --verbose --print-certs` PASS, one RSA2048 signer, APK v2.
Certificate SHA-1: `48514863fff4815cba53d7924e1ede31abdfcfdf`.
Certificate SHA-256: `46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1`.
Read-only Firebase Management `androidApps.sha.list` confirmed both fingerprints
are already registered for the configured app. This does not replace release
Google-login UAT. No keystore, password or Admin credential was copied to the APK.

## Commands and results

From `mobile`:

- `flutter pub get --enforce-lockfile`: PASS.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub --reporter expanded`:65 passed.
- `flutter build apk --release --dart-define-from-file=ROOT/tmp/mobile-release.json`:
  PASS,46.2 seconds. Task-local `GRADLE_OPTS` selects existing JDK21.0.7.6;
  Flutter3.35.7/Dart3.9.2. No global Java configuration was changed.

Android Build Tools36.1.0 `apksigner` and `aapt dump badging` verified the actual
artifact's signature, package/version/SDK/ABIs and absence of the debuggable flag.
Archive inspection found no signing/Admin/environment files or PEM private keys.
Hosted HTTPS liveness/readiness and unauthenticated profile/ledger rejection PASS.

The initial signing password was rejected; the user corrected the private local
properties. An initial `--no-pub` release build then failed because the generated
registrant still referenced the dev-only integration-test plugin. The installed
Flutter tool skips release regeneration with that flag. Removing it produced the
APK successfully; the reusable release script now uses the corrected command.
No generated Java file or Flutter SDK was patched. Upstream evidence:
[Flutter issue169336](https://github.com/flutter/flutter/issues/169336).

## Runtime configuration and remaining checks

Ignored public build config points at `https://api-production-fc736.up.railway.app`,
Firebase authentication, participant mode, native FCM on, design mode off. Calendar
and time inputs use fixed WIB/UTC+07; whole rupiah inputs are supported. Backend
credentials are not Flutter defines.

Earlier in this session, the debug APK passed actual Google login, renewed consent,
FCM permission/token binding, one cloud-to-device data-only synthetic notification
and notification-tap navigation on physical Android15. Push preferences were
explicitly reviewed and confirmed. That test did not create financial records or
exercise an actual financial-warning outbox episode. API/worker/one Beat and both
backing services were SUCCESS; the final IaC plan had no changes. These are debug
device/cloud observations, not release APK device acceptance.

Gemini/OpenRouter is configured live with the owner's approved55-day upstream
retention and updated consent, no fallback and US$5 application lifetime cap.
Last observed OpenRouter credits were zero; the user deferred funding. No paid
model evaluation was run. Next: install the release APK on a suitable test device,
verify release Google login/FCM/voice, then run synthetic Gemini evaluation after
funding. The existing debug installation was preserved; no uninstall/data reset.
