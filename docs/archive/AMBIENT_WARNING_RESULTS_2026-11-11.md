> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Ambient balance warning, 11 November 2026

Scope: make existing current-balance warnings visible beside the balance and on
the bell, independent of push permission. Acceptance: persistent accessible banner,
known threshold/amounts, useful navigation, no client arithmetic, no false alarm on
unknown/equal/missing states, recovery/stale handling and uninterrupted manual entry.

## Behavior and files

- [Balance warning](../../mobile/lib/features/warnings/balance_warning.dart):
  soft-red surface, warning icon/title, exact recorded and safe balances and a
  Lihat peringatan action. Screen readers receive live-region semantics; the
  layout wraps on narrow screens/large text. No flash, sound or auto-dismiss.
- [Dashboard](../../mobile/lib/features/ledger/dashboard_view.dart): shows the banner
  and a coordinated balance-area gradient only when the backend current_below_safe
  flag is true, the threshold exists and the snapshot is available. No money
  comparison, shortfall calculation, inferred threshold or LLM decision exists in
  Flutter. Incomplete forecasts do not suppress the factual current-balance signal.
- [Ledger screen](../../mobile/lib/features/ledger/ledger_screen.dart): active-warning
  dot/bell semantics from a matching-revision backend warning snapshot, or current
  dashboard risk if warning reads fail. Resolved/unknown-rule/stale warning records
  do not activate the badge. The dot means active warnings, not unread/delivery
  count. The existing Peringatan screen/permission/preference controls are reused.
- Refresh hides old emphasis instead of claiming the old risk is current. Visible
  ledger pages reload on app resume when no edit, review, pending operation, child
  page or profile is active. Unsaved transaction input remains intact. Warning
  cache is cleared with other account data at logout.
- Permission denial and warning-service outage never hide a confirmed current
  risk or block recording. Native push, preferences/consent, episode rules,
  cooldown/quiet hours, backend arithmetic, providers and migrations are unchanged.

## Verification

Windows; Flutter3.44.0 / Dart3.12.0. From mobile:

- `flutter test --no-pub test/ambient_warning_test.dart test/dashboard_test.dart test/warnings_test.dart`:
  **24 passed**. Nine new tests cover push-denied + warning-outage recording,
  warning-page navigation without preference writes, missing/equal/unknown states,
  forecast-only/stale/resolved badges, refresh/recovery on resume, unsaved input,
  negative fractional money and320px/1.8x text/live-region rendering.
- `flutter test --no-pub`: **159 passed**, including the previous schedule,
  structured-assistant, monthly-transactions and account/retry checks.
- `flutter test --no-pub tool/capture_ambient_warning.dart`: **1 passed**.
  Actual LedgerScreen rendered at390px using local Geist/Material assets and
  synthetic data with push permission denied. Below-threshold and recovered
  screenshots visually inspected; ignored outputs are under `tmp/ambient-warning/`.
  These are widget captures, not physical-device or real OS-delivery tests.
- Scoped Dart formatting applied. Initial test-helper scrolling and lint issues
  were corrected before the successful checks above.
- Final `flutter analyze --no-pub`: **No issues found**.
- Root `python scripts/check_prep.py --workspace` and `git diff --check`: PASS;
  preparation integrity is separate from application/runtime verification.

No dependencies, endpoints or backend code changed for this slice. No live push,
provider call, real account data edit, release build, installation, deployment or
iOS/device acceptance was performed. Existing push delivery on the installed APK
has not been reverified by this work.

Next slice: rebuild the Android release and verify threshold changes, recovery,
background/resume and actual push permission/delivery on a physical device.
