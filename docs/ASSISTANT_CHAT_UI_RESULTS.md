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
