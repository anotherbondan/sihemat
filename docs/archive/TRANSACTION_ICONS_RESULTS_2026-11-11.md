> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Transaction icons, 11 November 2026

User requested the icons from the transaction mockup and a screenshot. Scope is
icon presentation; the existing monthly destination and full-list flow remain.

- New `mobile/lib/features/ledger/transaction_symbol.dart` uses existing Material
  outline icons for food, transport, work, education/printing, shopping, housing
  and communication. Unknown categories retain an income/expense arrow. Category
  and printing-note matching choose decoration only, never financial metadata.
- `transaction_card.dart` uses the shared 38px rounded symbol in both compact
  monthly records and the full list. Income uses soft green; expenses use soft
  maroon. Existing category/direction text remains readable, and decorative icons
  are excluded from duplicate screen-reader announcements. Narrow/large-text rows
  keep their stacked amount layout.
- `ledger_screen.dart` uses the mockup's two-way arrow for Transaksi navigation.
- No dependency, backend, money calculation, data write or classification change.

Checks from `mobile`:

- `flutter test --no-pub test/monthly_transactions_test.dart test/dashboard_test.dart tool/capture_monthly_transactions.dart --reporter expanded`:
  **19 passed**, including the synthetic capture. Existing edit/delete/retry,
  report failure/revision checks and 320px/large-text cases pass.
- `flutter analyze --no-pub`: **No issues found**.
- `git diff --check`: **PASS**.

Inspected the actual Flutter capture at `tmp/monthly-transactions/summary.png`.
Dated delivery copy: `tmp/transaction-icons-2026-11-11.png`. Synthetic data, not a
physical-device screenshot. Full suite not rerun for this decorative change.
No APK rebuild, deployment or device installation. Next slice: requested APK build
and phone acceptance.
