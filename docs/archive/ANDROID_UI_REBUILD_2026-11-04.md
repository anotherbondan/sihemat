> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Merge reconciliation and signed Android rebuild — 4 November 2026

Main fast-forwarded from `91891df` to `5bcdafd`, including both incoming commits.
Reapplying the preserved local STATUS edit produced one documentation conflict;
resolved by retaining the incoming entries and the local 3 November release entry.
The existing untracked 3 November evidence file was preserved. No additional
application source, dependency, lockfile, version or signing changes were needed.
The conflict stash remains as a recovery copy (`hebat-release-20261104-status`).

Artifact: `build/releases/hebat-0.1.2-20261104-ui.apk` (62,680,872 bytes).
Adjacent checksum: `build/releases/hebat-0.1.2-20261104-ui.apk.sha256`.
SHA-256: `57d485090b1d62e5cb5dc2dd90e41dee614bce5511f82a3d63eee786fad032a8`.
The conventional `mobile/build/app/outputs/flutter-apk/app-release.apk` is also
updated; older dated release copies are preserved.

Checks actually run:

- `git fetch origin`, `git merge --ff-only origin/main`, then manual STATUS
  reconciliation after `git stash pop`; no unmerged files remain.
- Flutter 3.44.0 / Dart 3.12.0, matching CI; task-local JDK 21.0.7.6 and
  `GRADLE_OPTS` setting `org.gradle.java.home` to that JDK.
- From mobile: `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS, 61 files, no changes.
- Root: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json`:
  PASS. Log: `tmp/release-20261104-build.log`.
- Script public production configuration validation and
  `flutter pub get --enforce-lockfile`: PASS; lockfile unchanged.
- Script `flutter analyze`: no issues; `flutter test`: 125 passed.
- Script `flutter build apk --release --dart-define-from-file=ROOT/tmp/mobile-release.json`:
  PASS; Gradle 91.2 seconds, reported 59.8 MB.
- Android Build Tools 36.1.0 `apksigner verify --verbose --print-certs`:
  PASS, v2 signature, one signer. Certificate SHA-256
  `46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1`
  matches the previously recorded release signer.
- Build Tools 36.1.0 `aapt dump badging`: package `id.ac.ui.hebat`, version
  `0.1.2+3`, minSdk 24, targetSdk 36, no application-debuggable flag.
- PowerShell `Get-FileHash -Algorithm SHA256` verified the build and copied APK.
- `backend/.venv/Scripts/python.exe scripts/check_prep.py --workspace`: PASS;
  preparation integrity/reference checks only, separate from application tests.
- `git diff --check`, `git diff --cached --check`, conflict-marker scan: PASS.

The initial direct PowerShell script invocation was blocked by execution policy;
the documented process-local `-ExecutionPolicy Bypass` invocation above succeeded.
Existing Gradle/AGP/Kotlin future-compatibility notices remain nonfatal.

No device installation, backend deployment, paid-provider calls or backend tests
were performed in this slice. New report/projection backend behavior was integrated
from the incoming commits; compatibility with the hosted backend is unverified.
Next slice: verify that compatibility, then physical-device UI and two-owner UAT.
