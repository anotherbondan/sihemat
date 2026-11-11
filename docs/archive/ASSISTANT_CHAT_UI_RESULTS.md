> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Direct assistant chat, 3 November 2026

User scope: Assistant should be a conversation without a conversation picker or
mandatory new-conversation action. Acceptance: existing chat opens automatically,
empty accounts can send immediately, uncertain retries remain duplicate-safe,
and financial confirmation/account boundaries remain intact.

Changes in mobile/lib/features/assistant/assistant_screen.dart:
- Remove title, conversation list and new-conversation controls. Show the composer
  immediately, with loading/error guards.
- Select the latest-created conversation across the UUID-paginated API results;
  keep the active conversation on refresh. Load its messages/drafts normally.
- With no conversation, explicit Send captures the message, creates the internal
  conversation, then sends once. Opening/typing creates no backend record. An
  uncertain or malformed create response retains the exact pending operation/key
  and captured message for explicit retry. Disposal prevents late continuation.
- Keep review/confirmation of drafts, history deletion confirmation and manual
  transaction fallback. Backend routes/financial calculations are unchanged.

Tests cover empty first send, reopening, unavailable/malformed creation retry,
latest conversation across pagination and disposal before creation completes.
Existing correction/confirmation, stale draft, account switch, deletion and small
phone keyboard checks remain. The Android integration fixture no longer creates
or names a conversation manually.

Checks from mobile, Flutter3.44.0/Dart3.12.0:
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS,46 files,0 changed.
- `flutter analyze --no-pub`: PASS, no issues after removing an unused import
  and adding the lint-required braces to the creation-response guard.
- `flutter test --no-pub`: PASS,93 tests (13 assistant tests).

No real account was modified, no paid provider call, deployment or APK rebuild.
Legacy separate conversations are preserved but this screen exposes the latest
one; this slice does not merge legacy histories. Android integration/device visual
checks were not run. Next slice: inspect direct-chat flow on Android and rebuild
the APK with this and the opening-balance UI update.

## Composer reference follow-up, 3 November

User supplied a compact chat-input reference. Replace the labeled panel/large
text button with a rounded inline field and48px circular primary send icon.
The field grows up to four lines, retains the4000-character limit and uses newline
as its keyboard action. Sending remains an explicit button action; whitespace-only
input disables send. Keep the tooltip/accessibility label and existing blocked,
uncertain-operation and review guards. SafeArea and narrower horizontal padding
keep the composer above navigation/keyboard. No new attachment/emoji service or
backend API was introduced by interpreting the visual reference.

Unit/integration selectors now use the stable input key and send tooltip. Expanded
the small320px-phone test to four lines with keyboard visible, checking a48px
send target and that Enter/typing still create no operation. The late-disposal
test now pumps the controller-listener update before tapping send. A Material
ancestor was restored within the standalone composer after route/consent tests
exposed its absence when there is no enclosing Scaffold.

Verification from mobile:
- `flutter test --no-pub test/assistant_test.dart test/release_features_test.dart
  --reporter expanded`: PASS,24 tests after those corrections.
- `flutter test --no-pub --reporter expanded`: PASS,101 tests, including the final
  four-line/Enter checks.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS,51 files,0 changed. `flutter analyze --no-pub`: PASS, no issues.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`: PASS,
 12 synthetic screens captured. Asisten shows example text entered but not sent;
  tmp/shadcn-asisten.png visually inspected. Integration/device fixtures were
  updated but not executed. No APK rebuild or backend/provider calls.

Next: inspect composer keyboard/selection on Android and rebuild the APK.
