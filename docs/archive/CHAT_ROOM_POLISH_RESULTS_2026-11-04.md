> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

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


## Subsequent user-requested rebuild

From mobile with process-local JBR21.0.11 JAVA_HOME/PATH and GRADLE_OPTS:
`flutter build apk --release --split-per-abi --dart-define-from-file=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/mobile-release.json`
PASS, Gradle47.4s. Existing public participant config and release signer retained.
No source/dependency changes for the build. Existing future Gradle/AGP/Kotlin
compatibility warnings remain. No tests/analyzer rerun for build; previous133
Flutter tests/clean analyzer are separate evidence.

| File in build/releases | Bytes | SHA-256 |
|---|---:|---|
| hebat-0.1.2-20261104-chat-arm64.apk |21255550|a927c3abe191daed74d8d0da313b75b0bdc0be58c8d7e8bca931478fdbd6d27c|
| hebat-0.1.2-20261104-chat-arm32.apk |18897634|4656159bd56e7781fe797d5a716096125cd0f09faa0632d318dc83e8b54b736d|
| hebat-0.1.2-20261104-chat-x86_64.apk |22712666|1dd1626a64561310e502d51e41e748573b1294774b9fc483377c2900e31092ff|

Conventional hebat-release.apk is ARM64, identical to hebat-release-arm64.apk;
ARM32/x86_64 conventional copies updated too. Each has adjacent checksum.
Main APK apksigner verification PASS (v2, one signer); aapt reports id.ac.ui.hebat,
versionName0.1.2, actual versionCode2003 and native-code arm64-v8a.
No device installation/backend deployment. Previous dated RQ2 artifacts preserved.
