> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Mobile CI report implementation repair, 4 November 2026

Scope: repair the GitHub Actions failure in transaction_report_test.dart without
removing assertions or changing dependency constraints. User log shows dependency
resolution succeeds; the four undefined-symbol/parameter analyzer errors stop CI.

Cause: commit638f51a contains report tests/fixtures/backend fields for the refined
report UI, but transaction_report_screen.dart contains the older implementation.
The actual source lacks reportMoney, reportExpenseText and selectedMonth, plus
behavior asserted by the existing tests (net summary, selected bar styling,
example badge, balance info,48px navigation and bottom spacing).

Repair:
- Restore the previously authored slim-bar report implementation from the local
  tmp/report-slim-source.dart recovery copy, inspected against the documented
  TRANSACTION_REPORT_RESULTS refinements and the existing7 report tests.
- The tracked `mobile/lib/features/ledger/transaction_report_screen.dart` now
  includes the formatting/color symbols and chart selectedMonth argument/call,
  retaining9px maroon/rose bars and a shared visual scale. Selected-month summary,
  backend-provided net_cashflow/cashflow_status, synthetic-only badge, info dialog,
  navigation/spacing and request-generation guard are restored together.
- No financial arithmetic moved to Flutter: backend exact decimal strings remain
  authoritative; BigInt/doubles are used only to normalize bar pixel heights.
- No test, workflow, dependency, lockfile, backend API or data change in this repair.
  The new-version notices from pub are informational; no package update is needed
  to fix these errors.

Verification targets the same Android-job commands in
.github/workflows/application.yml, locally with Flutter3.44.0 / Dart3.12.0,
matching the CI pin. Local Windows checks do not constitute a GitHub-hosted run.

Completed initial checks:
- `flutter pub get --enforce-lockfile`: PASS; lockfile unchanged.
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS,61 files,0 changes.
- `flutter analyze`: PASS, no issues (whole mobile project).
- Root `git diff --check` and `python scripts/check_prep.py --workspace`: PASS.
  Preparation integrity is separate from application tests.

- `flutter test`: PASS,125 tests, including all7 existing report tests. Output:
  tmp/ci-mobile-tests-20261104.log. No tests were changed or disabled.
