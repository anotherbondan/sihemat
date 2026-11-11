> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection state fixes — 4 November 2026

Scope: prevent obsolete projection results from appearing current after a failed
refresh/simulation, keep stopped schedules readable, and expose the calculation
basis. Acceptance: obsolete results disappear, reload/recalculate recovers, stopped
rules render without amount/date fields, and conditional results stay conditional.

Changes:
- `mobile/lib/features/planning/planning_screen.dart`: clear baseline and scenario
  before refreshing or calculating (including simulations); use the actual list
  controller to bring refresh errors into view. Render stopped rules before reading
  their absent financial fields. Show server-recorded balance, reference time and
  schedule-only basis above the graph; explain that unresolved due items are
  excluded pending review. Financial arithmetic and persisted account data unchanged.
- `mobile/test/planning_test.dart`: failed refresh/stale simulation regression tests
  and recovery, exact displayed reference balance, and stopped-rule rendering.
  The two stale-result cases failed against the earlier application code and pass
  after the fix.

Checks:
- Backend: `uv run pytest tests/test_planning.py -q` — 5 passed, 6 integration tests
  explicitly skipped. Existing tests cover calendar recurrence, partial allocation,
  independent forecast/simulation fixtures, negative balances, risk and horizons.
- Mobile (Flutter 3.44.0 / Dart 3.12.0):
  `flutter test --no-pub test/planning_test.dart test/projection_chart_test.dart`
  — 16 passed, including narrow/large-text display and owner-switch behavior.
- Mobile: `dart format --output=none --set-exit-if-changed lib/features/planning/planning_screen.dart test/planning_test.dart`
  — PASS, 2 files, 0 changes.
- Mobile: `flutter analyze --no-pub` — PASS, no issues.
- Root: `git diff --check` and `python scripts/check_prep.py --workspace` — PASS.
  The initial strict `python scripts/check_prep.py` correctly refused the existing
  private local `.env`; the workspace check passed without modifying that file.
  Preparation integrity is separate from application testing.

Limits: no new PostgreSQL integration run, APK build/install, deployment or live
account inspection. The reported numerical mismatch has no concrete example yet;
passing existing arithmetic fixtures does not prove the user's live numbers correct.
No financial rule was changed without evidence. Next: reproduce the reported
number mismatch using its reference date, recorded balance and confirmed schedules,
then verify on the Android build.
