> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection page reference implementation, 4 November 2026

Scope: user supplied an HTML composition and requested the actual projection page
in that style, with screenshots extending through the bottom. The HTML is a visual
reference; its example amounts and uncertainty-band copy are not financial policy.

Changes:
- `mobile/lib/features/ledger/ledger_screen.dart`: projection header now has a
  left-aligned Proyeksi saldo title, back action and solid reference-maroon header.
  Synthetic-only Contoh data badge is passed through `mobile/lib/app.dart` from
  the existing designMode flag. Production accounts do not receive that badge.
  Existing navigation guard remains in _selectSection; pending writes stay locked.
- `mobile/lib/features/planning/planning_screen.dart`: calculated chart is first,
  with no nested chart panel or duplicate schedule/projection selector above it.
  Basis/details, horizon settings, simulation and schedule controls remain below;
  incomplete-data warning is still visible above an incomplete chart. Existing
  reference details remain in Rincian dan asumsi. Calculation returns scroll to top.
- `mobile/lib/features/planning/projection_chart.dart`: selected amount/date/delta
  precede the chart. Right-side axis labels, direct Riwayat/Proyeksi labels, source
  annotations, outlined source/reference markers, joined range control below the
  chart, and compact signed schedule rows follow the supplied composition.
  14-day local view is the page default. A window contains up to7/14/30 dates
  around the reference (without history, show the next requested number); Lihat
  seluruh horizon retains access to all backend dates. No new financial arithmetic.
  The faint fill is decorative; no uncalibrated uncertainty range is claimed.
- `mobile/lib/design/projection_preview_repository.dart`: explicit synthetic
  fixture for the reference dates and schedule names. Not used for authenticated
  account data or production calculations.
- `mobile/tool/capture_projection_page.dart`: mounts HebatApp and navigates the
  real bottom bar into the actual PlanningScreen, then calculates using the fake
  repository. Captures390x920 top/bottom phone views and one full-height view.
  The full view uses the scroll extent to include all collapsed sections and the
  final reload action, plus the real header and bottom navigation. No stitched
  HTML mockup or separate preview header. Final images visually inspected:
  `tmp/projection-page-top.png`, `tmp/projection-page-bottom.png`,
  `tmp/projection-page-full.png`.
- Existing chart/planning tests updated for the new positions/disclosures and
  matching shared hit-test gutters. An intermediate large-text check exposed an
  over-wide schedule action; flex layout fixed it without reducing text scale.

Verification (from mobile):
- `flutter test --no-pub test/ledger_test.dart test/planning_test.dart test/projection_chart_test.dart tool/capture_projection_page.dart`:
  final26 passed. Includes account switching, stale/failed results, uncertain-write
  navigation guard, exact negative/huge money, zoom/scrub/keyboard/semantics,
  narrow/large text, explicit confirmation and actual full-page capture.
- `flutter analyze --no-pub lib/app.dart lib/features/ledger/ledger_screen.dart lib/features/planning lib/design/projection_preview_repository.dart test/planning_test.dart test/projection_chart_test.dart tool/capture_projection_page.dart`:
  PASS,7 targets, no issues.
- Root `dart format --output=none --set-exit-if-changed mobile/lib/app.dart mobile/lib/features/ledger/ledger_screen.dart mobile/lib/features/planning mobile/lib/design/projection_preview_repository.dart mobile/test/planning_test.dart mobile/test/projection_chart_test.dart mobile/tool/capture_projection_page.dart`:
  PASS,8 files,0 changed.
- `git diff --check` and `python scripts/check_prep.py --workspace`: PASS.
  Preparation integrity is not an application test.
- Whole-project analysis remains blocked by4 unrelated existing errors in
  test/transaction_report_test.dart (reportMoney/reportExpenseText/selectedMonth).
  Unrelated in-progress files were preserved; whole-project cleanliness not claimed.

Limits: synthetic Flutter render, not a physical Android capture. No backend change,
APK build/install or deployment in this slice. Existing font family and confirmed
financial rules retained. Next slice: compatible backend and Android release build,
then device review of this full page with authorized account data.


## Expanded-section screenshot follow-up

User requested screenshots of all Rincian dan asumsi, Periode proyeksi and Simulasi
pengeluaran contents. Capture tool now opens these sections and nested Tabel harian
and Sisa rencana jadwal. Renderer-region captures preserve the actual widgets and
include complete section height. Horizontal table is captured in both positions:
- tmp/projection-details-expanded.png (dates/income)
- tmp/projection-details-balances.png (expenses/closing balances)
- tmp/projection-period-expanded.png
- tmp/projection-simulation-expanded.png (through Coba simulasi)
All four were visually inspected. Synthetic fixture now includes complete example
schedule identifiers, explicit existing-rule assumptions and daily income/expense
strings matching its supplied net changes. No production widget, formula, live
account data or financial mutation changed in this follow-up.

`flutter test --no-pub tool/capture_projection_page.dart`:1 passed.
`dart format --output=none --set-exit-if-changed mobile/lib/design/projection_preview_repository.dart mobile/tool/capture_projection_page.dart` and
`git diff --check`: PASS. Scoped analyzer covers the fixture/capture tool.
