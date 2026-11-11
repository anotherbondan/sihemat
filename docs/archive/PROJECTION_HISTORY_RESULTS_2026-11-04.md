> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Connected history and projection chart, 4 November 2026

Scope and acceptance: user requested the supplied line-and-point reference with
brick-red history and green future values. User confirmed one connected chart
and a history window matching the selected projection duration.

Changes:
- `backend/app/services/planning_domain.py`: add exact daily `history` to each
  projection from the existing owner-filtered ledger snapshot. Window is30 prior
  days or3/6/12 prior calendar months, capped at the opening date. Carry forward
  actual daily closes; today's close is partial through server as_of and equals
  recorded_balance. Scenario purchases/reductions cannot change history.
- `mobile/lib/features/planning/projection_chart.dart`: connected brick-red
  (#641F2D) and green (#26845B) line, outlined markers, legend, reference-date
  divider, zero line and exact selected value above the plot. Daily points remain
  in the line; markers are spaced on long ranges. Touch/drag and accessible date
  buttons select both history and forecast. Empty history is explicitly labeled
  for compatibility with older servers; no fabricated history.
- `mobile/lib/features/planning/planning_screen.dart`: pass response history to
  baseline/scenario charts. Existing financial warnings/assumptions stay visible.
- `backend/tests/test_planning.py`: calendar windows, exact negative bridge,
  anchor cutoff, as_of/future transaction cutoff, timezone date boundary and
  invariant history across scenarios. Existing forecast/risk fixtures unchanged.
- `mobile/test/projection_chart_test.dart`: navigation across the history/future
  boundary and exact selected values. Existing huge/negative/zero/flat/empty,
  366-day, narrow/large-text and stale-state checks continue to pass.
- `mobile/tool/capture_projection_preview.dart`: repeatable synthetic phone
  capture. Inspected final `tmp/projection-history-preview.png`; no overflow,
  both colors/markers readable, selected amount and dates visible.
- API documentation, runtime Projection schema and DECISIONS updated. Existing
  unrelated working-tree changes preserved.

Checks (from backend):
- `uv run ruff format app/services/planning_domain.py tests/test_planning.py`:
  PASS; final files formatted.
- `uv run ruff check app/services/planning_domain.py tests/test_planning.py`:
  PASS.
- `uv run pytest tests/test_planning.py -q`:10 passed,6 integration skipped.
- `uv run pytest tests/test_planning.py tests/test_warnings.py tests/test_health.py -q`:
  17 passed,11 integration skipped.

Checks (from mobile):
- `flutter test --no-pub test/planning_test.dart test/projection_chart_test.dart tool/capture_projection_preview.dart`:
  18 passed, final run after marker/zero-line refinements.
- `flutter analyze --no-pub`: PASS, no issues.
- `dart format --output=none --set-exit-if-changed lib/features/planning/projection_chart.dart lib/features/planning/planning_screen.dart test/projection_chart_test.dart tool/capture_projection_preview.dart`:
  PASS,4 files,0 changes.

Root: `git diff --check` and `python scripts/check_prep.py --workspace` PASS;
preparation checks do not establish application behavior.

Limits: no live account inspection, real-DB integration, APK build/install or
backend deployment. Existing installed clients/services do not yet include this
change. History reflects current confirmed ledger edits/deletions, not archived
financial revisions. No forecast formula, authoritative write or dependency added.
Next slice: deploy the compatible backend and rebuild Android, then verify the
combined chart on a device using confirmed account data in an authorized release.
