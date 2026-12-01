# Appendix UI refresh — 1 December 2026

## Scope and acceptance
Improve the existing Flutter presentation and provide real-widget synthetic
screenshots for the appendix areas. Preserve exact backend values, financial
state, confirmation steps and permission-independent warnings. Acceptance:
clean scoped analysis, relevant existing regression checks, readable captures.

## Changes
- `mobile/lib/ui/theme.dart`: plum/maroon gradient, 64px toolbar, 76px navigation,
  14px input corners; existing font, contrast and control sizing retained.
- `mobile/lib/features/ledger/dashboard_view.dart`: left-aligned balance, green
  income and rose expense cards, compact spacing, shortcuts to existing Jadwal,
  Batas aman and Peringatan callbacks. Negative/unknown/breach states preserved.
- `mobile/lib/features/ledger/monthly_transactions_view.dart`: related backend
  totals grouped in one card; dates, category disclosure and manual entry retained.
- `mobile/tool/capture_appendix_redesign.dart`: reproducible actual Flutter
  capture at390x900 logical pixels, exported at2x, synthetic repository only.

## Verification performed
- Dart formatter on the four changed Dart files: PASS.
- `dart analyze lib/ui/theme.dart lib/features/ledger/dashboard_view.dart
  lib/features/ledger/monthly_transactions_view.dart
  tool/capture_appendix_redesign.dart` from mobile: No issues found.
- Standard `flutter test --no-pub test/dashboard_test.dart
  test/ambient_warning_test.dart test/monthly_transactions_test.dart`: BLOCKED
  before suite loading by sandbox loopback socket error10057. No tests passed
  through this command.
- Standalone Flutter tester:35 tests PASS in7s, importing and grouping the
  existing dashboard, ambient_warning, monthly_transactions, transaction_input
  and ui_audit suites. Includes320px/double-text layout, negative/exact values,
  push denial/outage, stale revisions, duplicate/retry identity and review flows.
- Final screenshot capture:1 test PASS in3s. Ten individual screens saved under
  `tmp/redesign-20261201`, including projection input/result and manual entry.
  Dashboard, transactions, projection result and overview visually inspected.
- `git diff --check`: PASS (line-ending notices only).

### Standalone execution details
The installed SDK is read-only to this sandbox. A scratch copy of Flutter3.44.0
was made at `tmp/flutter-sdk`; Dart3.12.0 was used. No packages were added.
Set APPDATA to `tmp/tool-home`, CI=true, FLUTTER_SUPPRESS_ANALYTICS=true and
FLUTTER_SKIP_UPDATE_CHECK=true for tool startup. From mobile, compile with:

```powershell
& ../tmp/flutter-sdk/bin/cache/dart-sdk/bin/dartaotruntime.exe ../tmp/flutter-sdk/bin/cache/artifacts/engine/windows-x64/frontend_server_aot.dart.snapshot --sdk-root ../tmp/flutter-sdk/bin/cache/artifacts/engine/common/flutter_patched_sdk/ --target=flutter --enable-asserts --no-link-platform --no-print-incremental-dependencies --packages .dart_tool/package_config.json --output-dill ../tmp/appendix-capture-final.dill tool/capture_appendix_redesign.dart
$env:FLUTTER_TEST='true'
& ../tmp/flutter-sdk/bin/cache/artifacts/engine/windows-x64/flutter_tester.exe --disable-vm-service --enable-checked-mode --verify-entry-points --enable-software-rendering --skia-deterministic-rendering --non-interactive --use-test-fonts --disable-asset-fonts "--flutter-assets-dir=$((Get-Location).Path)\build\unit_test_assets" ../tmp/appendix-capture-final.dill
```

The same compiler/tester flags were used for `.dart_tool/redesign_checks.dart`
and `../tmp/redesign-checks-final.dill`. That temporary harness imports the five
suites named above and calls each suite's main in a separate Flutter test group.
The final capture log is `tmp/appendix-capture-final.log`.
Font assets are loaded inside runAsync so the standalone fake clock cannot
strand an asset future created outside the real async zone.

## Limits and next slice
Only presentation and existing navigation shortcuts changed. No APK build,
deployment, live account/provider call, iOS build or device acceptance performed.
PDF appendix labels were read, but original embedded images could not be obtained
as local pixels; this is not a pixel-exact recreation. Synthetic fixtures on
different pages are examples, not a reconciled participant account.
Next slice: user review of these screenshots, then apply requested visual
adjustments and build an Android APK if requested.

## Follow-up: populated assistant screenshot
User requested visible AI content and a tidier assistant screenshot. Updated
assistant_screen.dart with maroon user bubbles, explicit Asisten/AI identity,
bordered reply cards and a rounded composer. structured_reply.dart groups literal
backend display rows in a tinted table and compacts section spacing. No message
submission, calculations, draft confirmation or provider behavior changed.

Added tool/capture_populated_assistant.dart: actual AssistantScreen with a local
synthetic repository; screenshots include both question and answer. Summary and
simulation fixtures are separate examples; the simulation uses the existing
contract values. Capture resets the scroll to show the conversation beginning.
The surrounding Scaffold/navigation are screenshot harness controls.

Checks: formatter PASS; standalone Flutter tester28 assistant/voice/UI-audit tests
PASS in5s; populated capture1 test PASS in1s. Both PNGs visually inspected.
Same compiler/tester flags as above; entrypoints were
.dart_tool/ai_polish_checks.dart and tool/capture_populated_assistant.dart, kernels
../tmp/ai-polish-checks.dill and ../tmp/populated-ai.dill. Logs:
tmp/ai-polish-checks.log and tmp/populated-ai-capture.log.
No live AI call, APK rebuild, deployment or physical-device check.
