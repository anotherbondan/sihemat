> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Transaction report — 4 November 2026

User request: report menu within Transactions, with the supplied report reference
and existing HEBAT colors. Acceptance: accessible report entry/back navigation,
monthly closing balance, six-month income/expense chart, selected-month totals
and records, read-only exact backend data, errors/retry and small-screen support.

Implementation:
- `backend/app/services/transaction_report.py`: typed read-only report, using
  existing ledger reconciliation for every financial total; one server reference,
  account timezone, six-month series, partial/missing history, latest20 selected-
  month records and explicit has_more. Historical closing balance is distinct
  from current balance. Pre-anchor months have null totals. Calendar/future/anchor
  validation, exact Decimal money and negative balances preserved.
- `backend/app/services/ledger.py` and `ledger_routes.py`: authenticated
  `GET /transaction-report?month=YYYY-MM-01`, under the existing owner-profile lock
  and active owner-only SQL predicates. No mutation, receipt or provider call.
- `mobile/lib/features/ledger/transaction_report_screen.dart`: theme-colored
  monthly summary, income above/expense below the chart axis, month navigation,
  exact totals and records, coverage explanations, errors/retry, disposal and
  outdated-request guards. BigInt totals become doubles only for pixel heights.
- `ledger_screen.dart`: menu inside Transactions; report retains the selected
  bottom destination; back returns to the transaction list. Add transaction remains
  on the list. No fabricated bank accounts, card numbers or payment statuses.
- API contract/docs and engineering defaults updated. Synthetic preview fixture
  generated using backend reconciliation, with an identical shared JSON example.
  Preview adapter supports its October fixture only; normal app uses HTTP.

Verification:
- Backend `uv run pytest -q`: 201 passed,72 skipped at the time of this full run.
- Backend final focused `uv run pytest tests/test_transaction_report.py tests/test_ledger.py tests/test_health.py -q`:
  17 passed,4 DB integration tests explicitly skipped. Tests cover exact historical
  reconciliation, local month boundary/leap date, negative balances, partial/missing
  history, truncation without truncating totals, no mutation and authentication.
  A real-DB two-owner/deleted-row test is supplied but NOT run: local Docker engine
  is unavailable. No cloud DB was used as a replacement.
- `uv run ruff check app/services/transaction_report.py app/services/ledger.py app/ledger_routes.py tests/test_transaction_report.py tests/test_health.py`:
  PASS; same files `uv run ruff format --check`: PASS. Workspace-wide Ruff initially
  passed, then encountered concurrently edited, unrelated `tests/test_planning.py`
  formatting/line-length issues; those edits were preserved.
- `uv run python -m app.export_openapi --check`: PASS after regenerating the current
  workspace schema (including concurrent projection-history changes).
- Mobile `flutter test --no-pub --reporter expanded`: final118 passed;
  `tmp/transaction-report-mobile-final.log`. Four report tests cover entry/back,
  month/retry,320px/1.8x text, and disposal of late responses. An initial tooltip
  finder cast and narrow hero-label overflow were fixed before final checks.
- `flutter analyze --no-pub`: PASS, no issues.
- `dart format --output=none --set-exit-if-changed lib/features/ledger/transaction_report_screen.dart lib/features/ledger/ledger_screen.dart lib/design/design_ledger_repository.dart lib/design/transaction_report_fixture.dart test/transaction_report_test.dart tool/capture_ui_preview.dart`:
  PASS,6 files,0 changes.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`: PASS,
  including report capture; `tmp/transaction-report-preview-final.log`.
  Final report screenshot visually inspected and copied to
  `tmp/laporan-transaksi-2026-11-04.png`, synthetic390x844 phone at2x resolution.

Limits: no APK rebuild/install, backend deployment, device UAT or DB integration
execution. The hosted backend needs this new route deployed before an updated
mobile build can fetch reports there. No new dependency or schema migration.
Next slice: local DB ownership/deletion checks, then authorized deployment and
Android report navigation/scrolling review.


## User review refinements, 4 November

- Summary now immediately follows the closing balance: selected-month income,
  expense and backend `net_cashflow`/`cashflow_status`. Net excludes the opening
  balance; exact Decimal calculation is shared with report data, never in Flutter.
- Chart bars are20px wide, normalized against one maximum across both directions
  and all six months. Explicit zero-to-maximum scale and exact selected-month
  values are visible. Selected column has a background/border/bold month; other
  columns are subdued. Minimum column width44px, horizontal scrolling when needed.
- Maroon income versus warm-gray expense, with positional/up/down cues. Expense
  text #615B56 has6.69:1 contrast against white (test requires at least4.5:1).
- Zero currency fractions are hidden; nonzero cents and negative balances remain
  exact. Balance amount32px, net24px, section headings14px. Date and tappable info
  replace repeated card copy. Synthetic preview only carries a Contoh data badge.
- Month arrow targets48px; latest-month arrow is disabled with an explicit tooltip,
  dark disabled foreground and neutral disabled background. Removed permanent tap
  instructions. Bottom scroll padding104px plus system inset keeps final records
  accessible above navigation. Partial-history warnings remain visible.
- Demo income was previously genuinely identical each month. Regenerated synthetic
  fixture now varies month-to-month through backend reconciliation; no user data
  was changed. October income2500000 less expenses975000 gives net1525000.

Checks for this refinement:
- Backend `uv run pytest tests/test_transaction_report.py tests/test_ledger.py tests/test_health.py -q`:
 18 passed,4 real-DB tests skipped. New exact-cent surplus, existing deficit and
 zero-net cases verified. Local Docker remains unavailable; no live DB access.
- Scoped Ruff lint/format on report service and tests: PASS.
- Runtime OpenAPI regenerated; `uv run python -m app.export_openapi --check`: PASS.
- Mobile `flutter test --no-pub test/transaction_report_test.dart --reporter expanded`:
 7 passed. Includes20px/proportional heights, shared scale, selected styling,
 contrast, currency precision, demo badge,48px controls, info dialog and lifecycle.
- Mobile `flutter test --no-pub --reporter expanded`:122 passed;
 `tmp/report-refinement-mobile-tests.log`.
- Final `flutter analyze --no-pub`: PASS, no issues.
- Final synthetic preview capture: PASS;
 `tmp/report-refinement-preview-verified.log`. Opening and scrolled report both
 inspected; all three transaction amounts visible above navigation in detail view.
 Screenshots: `tmp/laporan-transaksi-revisi-2026-11-04.png` and
 `tmp/laporan-transaksi-revisi-detail-2026-11-04.png`.

No APK, device installation or deployment. Next: verify report contrast, scrolling,
month selection and accessibility on the rebuilt Android app after backend rollout.


## Bar-style follow-up, 4 November

User preference supersedes the20px/warm-gray chart styling:9px maroon income and
rose (#C27C8D) expense bars, fully colored, rounded only at their outer ends and
joined at the zero axis. Remove filled selection columns; retain bold/underlined
selected month and accessible selection state.48px month arrows,44px minimum
column targets, shared scaling, exact selected values, net summary, sample badge,
readable expense text and bottom spacing retained. No financial/backend changes.

`flutter test --no-pub test/transaction_report_test.dart --reporter expanded`:
7 passed, including updated9px/shared-scale/selection assertions and previous
precision/contrast/info/lifecycle/large-text checks. Synthetic preview regenerated
via `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`.
No APK or deployment. Next: device review in the rebuilt Android app.

Final follow-up checks: `flutter analyze --no-pub` PASS, no issues;
`dart format --output=none --set-exit-if-changed lib/features/ledger/transaction_report_screen.dart test/transaction_report_test.dart` PASS,2 files unchanged.
Preview PASS (`tmp/report-slim-preview.log`); inspected screenshot saved as
`tmp/laporan-transaksi-batang-ramping-2026-11-04.png`.
`python scripts/check_prep.py --workspace` and `git diff --check` PASS.
