# Chat room follow-up ? 4 November 2026

Scope: Flutter presentation only. Confirmed and expired draft cards are hidden;
active/stale drafts retain review/confirm. Backend data, messages, receipts and
ledger are not deleted or modified by the display filter. Successful confirmation
shows a short transaction-saved SnackBar.

Assistant replies now render separate lines/paragraph spacing, heading emphasis
and bold text, while list markers and unsupported markup remain literal text.
No external images/HTML execution or dependency was added. Money/date strings
remain backend output, not reinterpreted/calculated in the renderer. User messages
remain plain text. Existing historical-answer and provider-error warnings remain.

Removed unconditional jumpTo(0) at the end of every operation. Initial history
opening and a newly received assistant message use a stable message-ID anchor;
lazy rows are sought through the viewport before aligning the answer beginning.
Generation/conversation/disposal guards cancel obsolete callbacks. Long answers
start at their beginning rather than the end; composer stays outside history.
Review/edit deliberately focus the form beginning. Pagination captures the nearest
visible message anchor and restores its screen position after loading older data.
Network failures without a new answer do not request history-top navigation.

## Verification

From mobile:
- `flutter test --no-pub --reporter compact`:133 PASS (final suite; see handoff).
- `flutter analyze --no-pub`:No issues after fixing four initial lint infos.
- `dart format` on the changed screen, renderer and assistant tests:clean.
- Root `git diff --check`:PASS.

Added widget tests for confirmed/expired filtering versus actionable drafts,
heading/bold/list/unsupported markup with exact IDR cents, and a70-line new reply
after60 historical messages positioned at its beginning. Existing assistant
confirmation/retry/disposal/account-switch/composer guards pass in the suite.
Final focused assistant rerun:20 PASS, including cross-page anchor preservation.
The new pagination test initially caught a48px shift when the last-page button
disappeared; retaining its layout space corrected the issue. No physical device/visual screenshot acceptance, APK build,
backend change or Railway deployment in this slice. Physical long-history acceptance remains a next check. Earlier working-tree deployment documentation preserved.
