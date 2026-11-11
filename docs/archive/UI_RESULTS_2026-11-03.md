> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Phone UI implementation: Transaksi, Asisten, Proyeksi

Date: 2026-11-03. User explicitly authorized all three screens without additional
approval. Earlier proposal/history: [UI_REVIEW_2026-11-02](UI_REVIEW_2026-11-02.md).
White pages, rounded widget-style cards and brick-red actions remain the approved
direction. Scope is Flutter phone UI; no web implementation or new dependencies.

## Behavior and files

- `mobile/lib/features/ledger/transaction_card.dart`: compact note/amount hierarchy,
  explicit income/expense icons and labels, localized account-zone date, expandable
  metadata/allocations. Edit/Hapus are in a labeled menu. Selecting Hapus opens
  review; confirmation still performs the write. Full note remains in details.
- `ledger_screen.dart`: fixed Add above navigation, cached read-only expansion,
  fresh revision checks before editing/deleting, existing confirmation/idempotency
  flow preserved. Navigation hides during assistant keyboard entry.
- `assistant_screen.dart`: conversation manager, distinct user/assistant bubbles,
  concise draft cards, grouped full review/correction and pinned composer. Optional
  backend summary/date inputs and history deletion are under an expansion. Typing
  does not send; user still explicitly sends, reviews and confirms. Local fake mode
  is disclosed. Manual entry remains available when the assistant is unavailable.
- `planning_screen.dart`: Jadwal/Proyeksi segmented switch, horizon/input panel,
  conditional result panel with exact backend values, supporting basis/tables under
  Rincian dan asumsi, and expandable simulation controls. Missing coverage and
  unknown risk remain visible. Null risk never becomes a false no-breach date.
  Calculation errors return the scroll to the visible error. What-if still uses
  the existing backend endpoint and does not change baseline/ledger data.
- `mobile/lib/ui/panels.dart` shares section spacing/cards;
  `display_time.dart` adds display-only date labels. No financial calculation added.
- Widget tests cover confirmation/retry, fresh/stale metadata, long-list Add access,
  narrow/large text layouts, keyboard composition and uncertainty. Existing account
  switch and draft safety tests remain. Integration selectors follow the new menu
  and expandable sections; those backend-connected integration tests were not run.

## Exact verification

From `mobile` using installed Flutter 3.44 / Dart 3.12:

- `flutter analyze`: no issues.
- `flutter test`: **54 passed**, no exception or missed-tap warnings in final log.
- `dart format --output=none --set-exit-if-changed` for the 13 changed screen,
  helper, preview, widget-test and integration-selector files: 13 unchanged.
- Root `git diff --check`: passed, existing Windows line-ending notice only.

Native review used existing Android emulator-5554, API36.1, 1080x1920, with
`flutter attach -d emulator-5554 -t tool/ui_preview.dart` and hot restart/reload.
Last visual iteration reloaded 7 libraries in 1,133 ms; no new Gradle build needed.
Screenshots use `adb -s emulator-5554 emu screenrecord screenshot <directory>`.

## Screenshots and limits

Codex visualization artifact folder `hebat-ui`:

- `10-transaksi-widgets-android.png`: transaction list and fixed Add.
- `11-asisten-widgets-android.png`: synthetic conversation and composer.
- `12-proyeksi-widgets-android.png`: conditional result and simulation entry.
- `13-asisten-keyboard-android.png`: native keyboard, reachable Send, navigation hidden.

All screenshots are synthetic, debug-only previews, visibly marked DATA CONTOH.
`mobile/tool/ui_preview.dart` supports read-only metadata/history and one fixed
30-day projection snapshot. Its POST projection response is a static display
fixture, not a financial calculator; all financial/history mutations, other horizons,
simulation and provider calls remain unavailable. No secure session is created.
The unchanged fixture balance is not evidence that real future cash flow is flat.

This slice does not reverify real authentication/backend flows, live AI, provider
quality, release builds, physical devices, TalkBack or iOS. Earlier milestone
evidence is historical, not rerun. No production/readiness/research claims follow.
Next separate UI slice: transaction entry/review forms and their field ergonomics.
