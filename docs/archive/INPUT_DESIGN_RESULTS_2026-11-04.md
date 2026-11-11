> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Input design — 4 November 2026

Scope: apply the user's supplied reference to all application text inputs: small
persistent labels above the control, white fill, thin outline, 6px corner radius,
consistent padding and brick-red focus. Keep money, confirmation, date/time,
disabled, error, retry and account-isolation behavior intact.

Implementation:
- `mobile/lib/ui/text_field.dart`: shared labeled text control, accessible labels,
  original editable-control keys, helpers/errors, counters, exact text values,
  multiline, keyboard actions and callbacks. Rp prefixes remain visible when empty.
- `ui/theme.dart`: shared default/focus/error/disabled borders and input spacing.
- Ledger, assistant, planning and effective-time fields use the shared control;
  date-only fields use the same external label layout. Date/time buttons match the
  smaller corners. Assistant composer outline also uses the smaller radius.
- Existing test/integration finders now locate external labels and their editable
  descendants. One ledger test settles scrolling before tapping its review action.
  No financial/domain assertions were removed.

Verification from `mobile`, Flutter 3.44.0 / Dart 3.12.0:
- `flutter test --no-pub --reporter expanded`: PASS, 113 tests;
  `tmp/input-design-tests.log`.
- After the final editable-key forwarding adjustment:
  `flutter test --no-pub test/assistant_test.dart test/effective_time_test.dart test/dashboard_test.dart test/ledger_test.dart test/planning_test.dart --reporter expanded`:
  PASS, 52 tests; `tmp/input-design-final-focused.log`.
- `flutter analyze --no-pub`: PASS, no issues.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS, 56 files, zero changes.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`:
  PASS, 17 synthetic captures; `tmp/input-design-preview.log`. Final opening-balance
  and transaction captures visually inspected. Shared label, outline, prefix and
  date/time geometry verified. Delivered screenshot:
  `tmp/input-design-saldo-awal-2026-11-04.png` (390x844 logical phone, 2x image).

Initial test run exposed two old internal-label finders and a tap before scroll
settlement; fixed without weakening confirmation/account-switch checks. Analyzer's
widget-key warning was corrected with separate wrapper and editable-control keys.

No new dependencies, backend changes, live account access, APK rebuild or deployment.
Screenshots use synthetic data. Next slice: verify keyboard/focus and scrolling on
the rebuilt Android app.
