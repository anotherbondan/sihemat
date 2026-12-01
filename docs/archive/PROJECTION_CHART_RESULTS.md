> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection chart, 3 November 2026

Scope: make a graph the main projection view. Acceptance: backend daily values
render as a readable line, negatives remain visible, dates/amounts are inspectable,
and incomplete data/assumptions remain distinguishable from a complete forecast.

Files:
- mobile/lib/features/planning/projection_chart.dart: native line chart with all
  daily points, labeled extent/dates, dashed zero, touch/drag selection, exact
  selected amount and previous/next buttons with screen-reader labels/live region.
  No dependency added. Canonical money is converted to BigInt cents for pixel
  normalization only; doubles never represent domain monetary results. Includes
  zero in the extent, handles empty/single/flat series and resets on new data.
- planning_screen.dart: baseline and scenario share the chart. Monetary summary
  and table stay under Rincian dan asumsi; completeness and backend risk remain
  visible. No backend, schedule, simulation-write or financial-rule changes.
- projection_chart_test.dart and planning_test.dart: touch/button selection,
  huge exact decimals, negative/zero, empty data, flat/single point,366-day horizon,
  new snapshot,320px/large-text layout and active-screen warning/detail behavior.

Checks from mobile (Flutter3.44.0/Dart3.12.0):
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS,48 files,0 changed.
- `flutter analyze --no-pub`: PASS, no issues.
- `flutter test --no-pub`: PASS,100 tests.
- After moving the redundant ending-balance summary into details,
  `flutter test --no-pub test/planning_test.dart test/projection_chart_test.dart`
  PASS,13 tests, checks the final affected views separately.

Initial targeted checks exposed an incorrect tooltip widget cast in the test and
an old test that tried scrolling downward to a now-offscreen earlier button; both
test finders were corrected. No application assertions were bypassed.

Limitations: no APK rebuild, device visual inspection, live account or provider
calls. Connecting daily closing balances does not establish intraday liquidity
or predictive accuracy. Next slice: inspect on Android and rebuild the delivery APK.
