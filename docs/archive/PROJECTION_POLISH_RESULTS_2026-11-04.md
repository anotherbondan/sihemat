> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection chart refinement, 4 November 2026

Scope: implement the user's eight-part critique of the connected chart. The new
single-maroon solid-history/dashed-future direction supersedes the earlier green
future request. Acceptance: useful plot occupancy, clearly labeled axes/reference,
readable numbers, exact server summaries/deltas, accessible scrubbing and schedule
context, without changing forecast formulas or creating certainty claims.

Implementation:
- `mobile/lib/features/planning/projection_chart.dart`: visible-value min/max
  plus10% visual padding; flat series get10% absolute padding with a1-rupiah
  floor. Zero and confirmed safe threshold are shown only inside that extent.
  Three labeled gridlines, shared plot gutters and collision-filtered date ticks
  (every3 days in short views plus the reference date). No forced zero baseline.
- One brand-maroon accent: solid history, continuously dashed future, subtle area
  gradient and only reference/selected markers. Direct Hari acuan label replaces
  the legend. Selected value omits ,00 but preserves nonzero cents exactly;
  axes use rb/jt/M/T and dates omit repeated year text.
- Backend-supplied projected minimum/date summary and daily change above the
  chart. Forecast extrema annotate available schedule source names; selected
  dates show their source. Confirmed remaining schedule amounts/dates appear
  below the chart, with progressive disclosure after3 items. No invented causes.
- 7H/14H/30H/All controls zoom the visible days on either side of the reference,
  without changing the backend horizon, ledger or assumptions. Touch/drag shows
  crosshair/tooltip and hides the initial hint. Semantic date actions and keyboard
  arrows preserve accessible daily selection without ambiguous small arrow buttons.
- Info button opens a scrollable explanation sheet, including the partial
  reference-day cutoff and view-window semantics. Repeated heading/legend/footer
  removed. Only the synthetic preview uses the small Contoh data badge.
- `backend/app/services/planning_domain.py`: additive exact Day.daily_change and
  Projection.minimum_on/maximum_on metadata, with earliest tie dates. First
  opening-anchor day has no prior-close comparison. Existing forecast, risk,
  minimum, history/ownership and read-only scenario behavior preserved.
- `mobile/lib/features/planning/planning_screen.dart` passes metadata/schedules.
  Runtime Day/Projection schemas, API and DECISIONS document the additive fields.
- Tests cover zoom, drag, keyboard/semantic selection, info sheet, exact metadata,
  negative/huge/flat/single/empty values, narrow/large text, stale-state recovery
  and existing incomplete-data warnings. The initial accessibility test exposed
  missing semantic neighbor values; these were supplied. The info-sheet test
  exposed height overflow, fixed by scrolling its contents.

Verification:
- Backend: `uv run pytest tests/test_planning.py tests/test_warnings.py tests/test_health.py -q`:
  17 passed,11 DB integration tests skipped. Assertions include exact daily change,
  null anchor-day change, extrema dates, calendar windows and scenario invariance.
- Backend: `uv run ruff check app/services/planning_domain.py tests/test_planning.py`
  and `uv run ruff format --check app/services/planning_domain.py tests/test_planning.py`:
  PASS,2 files formatted.
- Mobile: `flutter test --no-pub test/projection_chart_test.dart test/planning_test.dart tool/capture_projection_preview.dart`:
  final19 passed after the accessibility/sheet fixes and schedule-row refinement.
- Mobile: `flutter analyze --no-pub lib/features/planning test/projection_chart_test.dart tool/capture_projection_preview.dart`:
  PASS, no issues in the3 specified targets.
- Mobile: `dart format --output=none --set-exit-if-changed lib/features/planning/projection_chart.dart lib/features/planning/planning_screen.dart test/projection_chart_test.dart tool/capture_projection_preview.dart`:
  PASS,4 files,0 changes.
- Whole-project `flutter analyze --no-pub`: FAIL with4 errors in the concurrently
  edited `test/transaction_report_test.dart` (missing reportMoney/reportExpenseText
  and selectedMonth). Those unrelated in-progress files were preserved; this
  slice does not claim the whole mobile workspace is clean.
- Root `git diff --check` and `python scripts/check_prep.py --workspace`: PASS.
  Preparation checks are distinct from application tests.
- Final synthetic captures `tmp/projection-history-preview.png` and
  `tmp/projection-scrub-preview.png` were visually inspected at390px width:
  useful plot occupancy, contrasting dash pattern, labeled axes/reference,
  aligned dates, annotations and selected tooltip. The schedule list scrolls;
  its large-number amount now sits below the date rather than in a narrow trailing
  column. No synthetic badge is added to the production screen.

Limits: no calibrated uncertainty band, live-account validation, real PostgreSQL
integration run, APK build/install or deployment. Unknown metadata from older
servers is not fabricated. The full financial horizon's minimum remains labeled
as such when the user zooms locally; projection warnings remain conditional.
Next slice: compatible backend/release rebuild and device review after authorized
release verification.
