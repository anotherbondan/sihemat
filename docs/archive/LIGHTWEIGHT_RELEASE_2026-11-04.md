> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Lightweight Android release — 4 November 2026

User-authorized scope: replace shadcn while retaining the current composition,
reduce unnecessary APK contents, overlap independent reads, virtualize chat, and
rebuild release APKs in one work sequence. Tests, analyzer, benchmarks and device
UAT were explicitly skipped. Existing work in STATUS and SKENARIO_CHECK was retained.

## Changes

- Shared cards/buttons now use Material; removed the shadcn layer and package font
  references. Kept the maroon/white palette, layout constants and Geist Sans.
  Five unmodified normal font weights and their matching OFL license are local
  assets. Removed shadcn and its now-unused transitive dependencies from the lockfile.
- Dashboard overlaps dashboard/transactions/warnings after onboarding. Warning
  failure still does not prevent display. Planning overlaps its four reads.
  AuthRepository's credential serialization, owner/session boundaries and financial
  revision checks remain in place; no financial arithmetic changed.
- Chat uses ListView.builder and keyed messages/drafts instead of eagerly creating
  every loaded history widget. Existing controls, pagination, composer and explicit
  transaction review/confirmation remain. The active conversation reloads directly;
  an explicit GET404 triggers latest-conversation selection, not a network-error fallback.
- Backend latest-only conversation read returns zero/one active owner-filtered row
  ordered by creation time descending and UUID ascending, plus an explicit selection
  marker. Flutter retains legacy pagination when the marker is absent. API docs and
  runtime OpenAPI were updated; no migration, provider call or hosted deployment.
- Adjusted the existing paginated assistant fixture to recognize the new request
  URL without claiming a test run. Ignored the generated Android Kotlin cache.

## Commands and actual results

- `flutter pub get` from mobile: succeeded; lockfile updated to remove dependencies.
- `dart format` on the changed Dart source files and assistant fixture: completed.
- `.venv/Scripts/ruff.exe format app/assistant_routes.py app/services/assistant.py app/services/assistant_models.py`
  from backend: completed; formatting only, no lint/analyzer run.
- `.venv/Scripts/python.exe -m app.export_openapi` from backend: exported the runtime
  contract with fake/disabled test settings; no test suite or service deployment.
- From mobile, JDK21.0.7.6 and task-local JAVA_HOME/PATH/GRADLE_OPTS:
  `flutter build apk --release --split-per-abi --dart-define-from-file=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/mobile-release.json`
  succeeded, Gradle157.4s. The first compilation failed on an unsupported FilledButton
  constructor alignment parameter; it was moved into ButtonStyle before the successful
  build. Existing Gradle/AGP/Kotlin future-compatibility notices remain.
- Copied the three APKs into build/releases; Get-FileHash generated adjacent SHA-256
  files. ZIP inspection of the main ARM64 artifact found only ARM64 native libraries,
  five local font weights plus license, and zero shadcn/country_flags entries.
- No unit/widget/integration tests, analyzer, benchmark, visual/device UAT, signature
  re-verification, installation or backend deployment were performed.

## Artifacts

Existing signing configuration and version0.1.2+3 retained. The conventional
`build/releases/hebat-release.apk` is now ARM64, identical to the named ARM64 copy.
Older dated APK archives were preserved. Artifact sizes are measured file bytes.

| Artifact in build/releases | Bytes | SHA-256 |
| --- | ---: | --- |
| hebat-release.apk / hebat-release-arm64.apk | 21,124,478 | `99eb6d83e3b05d6d4a28b79a529e79788dfcd6629b9757d2633260f00fbb780f` |
| hebat-release-arm32.apk | 18,815,714 | `34e6aba6f473d690524a942135363a23ed8240685981a2d6662291c6cd5f5a6d` |
| hebat-release-x86_64.apk | 22,647,130 | `9e4b26a39ebfaa259473e29a30492bf572b376f0cb66fc0404694add62c71959` |

ARM64 is66.30% smaller than the previous62,680,872-byte universal APK; this comparison
includes removing the other CPU architectures, not solely code optimization.
The removed package assets previously occupied approximately3.59MiB compressed;
the five retained font weights plus license occupy approximately0.28MiB compressed.

The older universal file under mobile/build may still exist and is not this release.
Use the artifacts in build/releases. Runtime RAM/FPS/startup gains and visual parity
are unmeasured. Latest-only selection on initial chat opening requires the matching
backend rollout; until then the legacy fallback remains, while active-chat reload,
parallel screen reads and lazy rendering are already in the APK.

Next slice: deploy the matching backend under release authorization and perform
physical-device functional/visual acceptance, including ownership, stale revisions,
long chat histories, explicit confirmation and notification-denied paths.
