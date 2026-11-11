> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Monthly Transactions UI, 11 November 2026

Scope: implement the selected Ringkasan Bulanan mockup as the default Transaksi
destination. Acceptance: backend-derived period totals; collapsible expense
categories; compact expandable transaction records; accessible add/edit/delete and
explicit confirmation; full-list/report access; safe loading/error/revision states;
readability on a small phone with large text.

## Behavior and files

- [Monthly view](../../mobile/lib/features/ledger/monthly_transactions_view.dart)
  presents period navigation, income, expense, exact signed net cashflow, optional
  coverage warning, expense categories, selected-month records and update time.
  Totals/category values come from the existing backend report, never client-side
  arithmetic or summing the latest20 records. Zero fractions are hidden for display;
  nonzero cents, negative values and missing category labels remain visible.
- [Ledger screen](../../mobile/lib/features/ledger/ledger_screen.dart) loads the report
  with existing account-scoped reads and checks its summary revision against the
  confirmed ledger basis. Changing month/refresh hides the previous report first.
  Failed/mismatched reports show reload and full-list actions without blocking manual
  entry from a valid ledger snapshot. The chosen month is retained for refresh.
  Report data, period and error state are cleared when logging out.
- [Transaction card](../../mobile/lib/features/ledger/transaction_card.dart) gains a
  compact layout for this view: note/category/time and signed amount, without the
  large card/icon repeated for every record. Expanding uses the existing metadata/
  allocation reads and explicit Edit/Hapus review paths. Original full-list cards
  and paginated access remain available through Semua transaksi. Back navigation
  restores the monthly view at the top. The detailed monthly report/chart remains
  accessible through Laporan transaksi.
- Existing session ownership, metadata revision checks, exact money serialization,
  visible confirmation and uncertain-operation retry semantics are preserved.
  No backend/dependency/migration/provider changes were made for this slice.

## Verification

Windows; existing Flutter3.44.0 / Dart3.12.0.

From `mobile`:

- `flutter test --no-pub test/monthly_transactions_test.dart test/transaction_report_test.dart test/dashboard_test.dart`:
  **25 passed** on the final code, including logout cache clearing. Covers the
  monthly default, backend category values, period reload,
  outage/mismatched revision, manual fallback, edit review, full-list/back navigation,
  320px/1.8x large exact negative values and existing ledger/report checks.
- `flutter test --no-pub tool/capture_monthly_transactions.dart`: **1 passed**.
  Actual LedgerScreen rendered with synthetic DesignLedgerRepository data and local
  Geist/Material icon assets. Collapsed and expanded category screenshots inspected
  at390px. Ignored previews: `tmp/monthly-transactions/summary.png` and `categories.png`.
- Scoped Dart formatting applied to changed ledger files, related tests and capture
  tool. Initial analyzer brace-style issues were corrected.
- Final `flutter analyze --no-pub`: **No issues found**.
- `flutter test --no-pub`: **150 passed**. Includes the final new assertion that
  compact Hapus opens a confirmation review and cancellation returns without a
  write, plus late monthly-report completion after disposal. Existing ownership,
  uncertain retry, schedule and structured-assistant checks remain passing.
- Root `python scripts/check_prep.py --workspace` and `git diff --check`: PASS;
  preparation integrity is separate from application/runtime checks.

No APK build, installation, backend rollout, real-account data writes, live provider
calls, device/iOS acceptance or research-success claim is included.

Next slice: verify hosted transaction-report compatibility, rebuild the Android
release and test month selection, record review and recording during report outage
on a physical device.
