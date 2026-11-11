> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection details reference refinement, 4 November 2026

Scope: implement the user's Rincian, periode, simulasi image as actual Flutter UI.
Acceptance: conditional status card, readable paired facts/bullets, compact daily
money table, signed schedule rows, consistent labeled period/simulation controls,
full-width main actions and paired footer actions; preserve backend authority.

Changes:
- `mobile/lib/features/planning/projection_details.dart`: status card based solely
  on backend completeness/risk (null risk is never an all-clear); localized period;
  paired facts without duplicate balance/time paragraphs; readable assumption
  bullets, four-column daily table with no repeated Rp/zero decimals and dashes
  for zero inflows/outflows. Nonzero cents and negative balances remain exact.
  Normal390px text fits all columns. Text-measured widths allow horizontal scroll
  at large text sizes or huge values. Row values remain associated with dates;
  final visible balance is bold. Schedule source/date/signed remaining amount
  replace raw identifiers; real uncertainty text remains when supplied. Unresolved
  due items retain explanation and the existing explicit review action.
- `mobile/lib/features/planning/projection_form.dart`: local reference-shaped
  outlined controls, input labels and read-only-simulation notice. Grouped IDR
  example input500.000 becomes exact API string500000.00; prior decimal input
  remains valid. No floating-point amount conversion, rounding or financial rule.
  Reject zero/negative/invalid grouping/overprecision/over-limit values. Empty
  example placeholders never become submitted financial facts.
- `mobile/lib/features/planning/planning_screen.dart`: uses these components for
  both baseline/scenario. One period-control implementation; full-width calculate/
  simulate actions; paired outlined schedule/reload footer. Reload returns to top.
  Existing guards, explicit confirmation flow, owner-bound repository, conditional
  warnings and read-only scenario requests remain in place.
- `mobile/lib/ui/text_field.dart` / `calendar_field.dart`: optional label-style
  and compact-calendar presentation arguments, defaulting to prior behavior.
  Only projection controls opt in; calendar still uses the existing picker path.
- Details/period/simulation expansion state uses PageStorage keys. Nested input
  scroll positions/table scroll have distinct keys, avoiding bool/double storage
  collisions exposed by early tests. Form provides its own Material ancestor so
  the existing standalone PlanningScreen use remains valid.
- Test finders updated for visible labels/disclosures; integration scenario label
  expectations aligned but device integration not run. New tests cover exact IDR
  normalization, no false safety message and huge negative decimals at320px/1.8x.
- `mobile/tool/capture_projection_page.dart`: captures the combined expanded
  sections from real app widgets through the footer. Inspected final synthetic
  `tmp/projection-refined-sections.png`; all four daily columns, both forms and
  footer actions visible. Individual section captures remain available.

Checks (from mobile):
- `flutter test --no-pub test/planning_test.dart test/projection_chart_test.dart test/projection_details_test.dart test/calendar_skeleton_test.dart test/release_features_test.dart test/ledger_test.dart tool/capture_projection_page.dart`:
  final43 passed, including read-only purchase/monthly-reduction payloads and
  exact grouped-IDR submission, stale results, owner switching, confirmations,
  native-control widget paths, narrow/large text and synthetic capture.
- `flutter analyze --no-pub lib/features/planning lib/ui/calendar_field.dart lib/ui/text_field.dart test/planning_test.dart test/projection_chart_test.dart test/projection_details_test.dart test/release_features_test.dart integration_test/planning_flow_test.dart tool/capture_projection_page.dart`:
  PASS,9 targets, no issues.
- Root `dart format --output=none --set-exit-if-changed mobile/lib/features/planning mobile/lib/ui/calendar_field.dart mobile/lib/ui/text_field.dart mobile/test/planning_test.dart mobile/test/projection_chart_test.dart mobile/test/projection_details_test.dart mobile/test/release_features_test.dart mobile/integration_test/planning_flow_test.dart mobile/tool/capture_projection_page.dart`:
  PASS,12 files,0 changes.
- `git diff --check` and `python scripts/check_prep.py --workspace`: PASS;
  preparation integrity is separate from application behavior.

One automatic Dart-fix invocation hit an analysis-server Windows perf-file shutdown
error. Style fixes were applied directly; the final scoped analyzer/formatter pass
is the verification evidence. Earlier failed checks exposed the scroll-state and
standalone-Material issues above; both corrected, without suppressing assertions.

Limits: no backend formula/API change, real-account/device test, integration run,
APK build/install or deployment. Unrelated report-test workspace errors remain
outside this slice; whole-workspace cleanliness is not claimed. Next slice:
Android release rebuild and device inspection of the expanded detail/form views.
