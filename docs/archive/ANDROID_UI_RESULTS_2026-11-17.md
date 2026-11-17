# Android UI selected improvements ? 17 November 2026

Local implementation on ui/android-selected-improvements, based on clean
main at session start (HEAD 1335617). No commits, installation or deployment. This implements
the user handoff, not a new product or financial policy.

## Implemented behavior

| Findings | Behavior and files |
| --- | --- |
| 2, 15 | ui/interaction.dart provides max(minimum, viewPadding.bottom), default 24dp, and Android transient vertical scrollbars. Standalone auth/profile/consent/health/warnings use bottom spacing. Shell navigation/footer/composer consume the inset once. Planning standalone uses its own bottom spacing. |
| 3, 18 | Daily table and monthly report chart use alpha-only dstIn edge hints, stops 0/.12/.88/1, following scroll/metric notifications. Full-width page slots remove clipping/hit-test barriers; horizontal content owns 24dp padding, ordinary content stays inset. Fitting content has no fade. |
| 12 | Shell owns four page controllers. Navigation reselect animates to minimum extent over 300ms/easeOutCubic, without reads/writes/subview reset. Back remains a separate action. Planning/assistant only dispose controllers they create. Locks and pending-operation guards remain. |
| 4, 6, 9 | Shared selection colors; display-only missing-string helper preserving valid original strings and existing fallbacks; tabular digits on financial values/tables. Inputs, raw conversation prose, exact money DTOs and date values are unchanged. The baseline has voice timing state but no rendered countdown; no new voice UI was introduced. |
| 8 | Best-effort Android selection feedback on custom changed selections, light feedback after authoritative confirmed persistence, medium feedback on foreground submission failures. Draft creation/edit/send and unknown results never pulse saved. Platform exceptions cannot affect submissions. Background refresh stays silent; Material controls/pickers keep their own feedback. |
| 11, 20, 22 | Planning/correction scrolling dismisses the keyboard; conversation scrolling stays manual. Picker/dialog/sheet/dropdown openings unfocus. Owned editable focus nodes skip readonly picker displays and dropdowns for Next. Done uses existing onboarding/manual/schedule/draft review or simulation calculation; allocation Done adds to review. Multiline notes/chat keep newline. Keyboard actions do not confirm ledger, consent or deletion. |
| 21 | ErrorWidget.builder installed before startup runApp paths. Self-contained Indonesian Material/directionality/theme fallback measures text before showing it, otherwise exposes an accessible icon. Tiny/unbounded constraints are supported. Only the exception runtime type is logged in debug builds, never exception text; no UI diagnostics, copy gestures, retries or replays. |

Manual editor now includes its review controls in the scroll content while the
keyboard hides the fixed footer. The focused matrix also exposed a projection
legend overflow at large text; its label now wraps with Flexible.

No backend/API/DTO/calculation, confirmation policy, package or lockfile changes.

## Actual verification

From mobile:

- dart format --output=none --set-exit-if-changed lib test integration_test:
  PASS (79 files, zero changed).
- flutter analyze: PASS, no issues.
- flutter test --reporter compact: PASS, 189 tests, including 20 focused Android
  UI tests in test/android_ui_improvements_test.dart.
- flutter test test/typography_matrix_test.dart test/android_ui_improvements_test.dart --dart-define=CHAT_CAPTURE_DIR=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/android-ui-2026-11-17 --reporter expanded:
  PASS, 21 tests; 84 PNGs (72 existing matrix captures + 12 expanded daily-table
  start/scrolled captures), Geist and MaterialIcons loaded for visual captures.
- flutter build apk --debug --no-pub: PASS on final source, final Gradle 9.5s, explicit native exit code 0.
  Output mobile/build/app/outputs/flutter-apk/app-debug.apk, 159973147 bytes,
  SHA256 6065315f47ef2aed3505d073cfdaf3282f5733cd2268a993ceb1bfa56d72d036.
- Final failure-view logging hardening was checked with flutter test
  test/android_ui_improvements_test.dart --plain-name 'friendly failure view'
  --reporter expanded: PASS, 1 focused test.

From root: git diff --check: PASS.

Coverage includes gesture/three-button inset simulations and keyboard-visible
reachability; fade pixel alpha at both ends/middle/fitting and resize/data
replacement; real chart/table full-width hit testing; all four tab reselects
without reads/writes or state/text loss; Back exiting subviews; missing display
values and exact negative amounts; Next traversal; onboarding/manual/schedule/
draft Done review and simulation Done calculation; modal cancellation and drag
focus behavior; success only after delayed persistence, unknown-result failure,
and unavailable haptic channels; borrowed controller ownership; tiny/large/
unbounded error slots and no visible diagnostics or copy gesture.

## Build troubleshooting

The first online Flutter attempt stalled on Gradle artifact resolution and was
cancelled after 410.6s; a retry was also cancelled after 139.1s. An offline
assembleDebug check (with the configured JDK21) identified an uncached version
listing for the pre-existing androidx.test:runner:1.2+ dependency. The official
Google Maven metadata URL responded HTTP200 via curl. A bounded Gradle retry:

    $env:JAVA_HOME='C:/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot'
    .\gradlew.bat assembleDebug --no-daemon --console=plain '-Dorg.gradle.internal.http.connectionTimeout=15000' '-Dorg.gradle.internal.http.socketTimeout=15000'

succeeded in 1m34s (200 tasks). The exact requested Flutter build then passed
without those overrides (16.4s, then a 9.5s run explicitly recording native exit code 0). No dependency pins, repositories or toolchain files
were changed. A preliminary direct Gradle command using the shell's JDK25
failed; the retry used the existing Flutter-configured JDK21.

Existing build warnings remain: Gradle8.12/AGP8.9.1/Kotlin compatibility notices,
KGP migration notice including google_sign_in_android, SDK XML/emulator duplicate
location warnings and a deprecated native Notification.Builder constructor.
They were not expanded into an unrelated toolchain migration.

## Visual evidence and limits

Captures live in ignored tmp/android-ui-2026-11-17/; logs in ignored
mobile/android-ui-*.log, mobile/ui-test-results.log. Representative inspection:
report/forecast/onboarding/assistant at 320px/2x; dashboard 390px/1x; review
390px/2x; warnings 320px/2x; login/forecast 600px/2x; report 320px/1x; daily table
320px/2x start/scrolled and 600px/1x fitting. Scrolling remains necessary at large
font sizes; long amounts may wrap and existing chart axis labels abbreviate.
No OS text scaling cap was introduced.

flutter devices --machine lists only Windows, Chrome and Edge; no Android
device/emulator. The user subsequently requested skipping Android device checks.
Physical navigation modes, keyboard/IME and modal cancellation, TalkBack and
haptics enabled/disabled were therefore SKIPPED, not verified. Notification
permissions and two-owner UAT also remain unverified. Widget assertions are not OS or research success evidence.
iOS build/signing was not attempted on Windows. No release APK, install or rollout.

Next slice: review this branch and debug APK before a separately authorized
release-preparation task. Device checks were excluded by the user for this task;
no participant/readiness conclusion follows from the automated checks.
