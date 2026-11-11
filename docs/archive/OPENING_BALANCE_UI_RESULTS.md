> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Opening-balance form, 3 November 2026

User scope: improve initial balance amount UI and focus the time input on the date.
Acceptance: clear Rp entry, calendar without a clock dialog, date-only review,
exact signed values, account-zone dates and explicit confirmation preserved.

Changes:
- ledger_screen.dart groups opening amount/date and optional safe balance into
  existing UiPanel sections. Amount has Rp prefix, readable type, numeric keyboard
  supporting signed decimals, examples and inline errors. Zero/negative opening
  balances remain supported; optional safe balance has its own explanation.
- effective_time.dart adds dateOnly mode with the existing account timezone
  conversion/fallback. Calendar stops at today; date edits preserve the current
  timestamp's clock and sub-second precision. Cancel leaves it untouched. No time
  dialog or full timestamp is displayed in opening input/review. Transaction input
  retains its existing controls. No backend financial rules were changed.
- Existing integration fixtures now find the renamed opening amount label.

Checks from mobile (Flutter3.44.0/Dart3.12.0):
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS,46 files,0 changed.
- `flutter analyze --no-pub`: PASS, no issues.
- `flutter test --no-pub`: PASS,88 tests. New coverage includes date rollover in
  Asia/Jayapura, no time dialog, cancel, exact clock preservation and zero/negative
  entry requiring confirmation on a360px-wide phone. Existing ownership, retry and
  confirmation tests pass. Initial targeted run found an ambiguous test button
  finder; narrowed to the calendar's TextButton before the passing full run.
- `git diff --check`: PASS.

No real account data was changed. Device integration fixtures were updated but not
executed; no emulator/physical-device visual inspection or APK rebuild for this
slice. Next slice: inspect the form on Android and rebuild the delivery APK.
