> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Flutter lockfile CI fix — 3 November 2026

Scope: align Android CI with the SDK that accepts the committed mobile lockfile.
Acceptance: strict dependency resolution succeeds without changing pubspec.lock;
report subsequent app checks separately from dependency resolution.

The reported CI run used Flutter3.35.7 and attempted to downgrade characters,
matcher, material_color_utilities, meta and test_api. Local `flutter --version`
reports Flutter3.44.0 / Dart3.12.0; strict resolution accepts the existing lockfile.
`.github/workflows/application.yml` now pins3.44.0, and mobile/README.md documents
the matching toolchain. No package versions or application behavior were changed.

Checks from mobile on Windows:

- `flutter pub get --enforce-lockfile`: PASS, exit0.
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  FAIL, exit1; cannot parse lib/features/auth/auth_gate.dart around lines247–249.
- `flutter analyze --no-pub`: FAIL, exit1;58 issues including existing syntax
  errors and undefined classes/methods/identifiers.
- `flutter test --no-pub`: FAIL, exit1;23 passed,8 failed at test-file loading
  because existing application sources do not compile. Errors include missing VoiceInputController and
  assistant/planning methods, missing MethodChannel import in app.dart, and
  missing effectiveTimeIso in ledger_screen.dart.

Root checks: `git diff --exit-code -- mobile/pubspec.lock` and `git diff --check`
PASS (exit0). Hosted GitHub Actions, Android build and device checks were not run
for this configuration change. Next slice: repair the existing source compilation
errors, rerun format/analysis/widget checks, then verify the hosted Android job.

## Follow-up: auth parser repair (3 November)

Scope: correct the closing syntax of the Scaffold return and StreamBuilder builder
callback in mobile/lib/features/auth/auth_gate.dart. Restore the HealthScreen
import used by the existing connection-check button. No layout or login policy
changes. Acceptance: the reported formatter command parses all sources and exits0.

New checks from mobile:

- `dart format lib/features/auth/auth_gate.dart`: PASS, exit0,0 changed.
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS, exit0,46 files,0 changed; supersedes the formatting failure above.
- `dart analyze lib/features/auth/auth_gate.dart`: unable to verify, exit1 on
  both attempts; Dart Analysis Server crashes during shutdown deleting its local
  perf file (Windows errno1920).
- `flutter test --no-pub test/auth_test.dart`: FAIL, exit1 at test-file loading;
  existing compilation errors remain in app.dart and ledger/assistant/planning
  sources. No auth_gate.dart parser or missing HealthScreen error was reported.

Next slice remains repair of the other compilation errors, followed by full
analysis/tests and hosted CI. No Android build/device validation was performed.
