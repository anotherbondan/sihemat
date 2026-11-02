# Read-only Android UI preview

Run from `mobile`: `flutter run -d emulator-5554 -t tool/ui_preview.dart --no-pub`.
This explicit debug entry renders the real HEBAT widgets and shared theme with
fixed synthetic snapshots. It does not call a backend, issue tokens, read secure
storage or save changes. The DATA CONTOH ribbon stays visible. The sample amounts
come from `contracts/examples/ledger-v0.1.json`; January 2026 dates are historical
fixtures, not current account data. Supported review surfaces: Beranda, Transaksi
and initial manual/opening forms. Other connected features are unavailable here.

Normal `lib/main.dart` and its authentication remain unchanged. Release/profile
preview builds are rejected. Native screenshots demonstrate layout only, not
backend integration, financial correctness, Google login or participant readiness.
