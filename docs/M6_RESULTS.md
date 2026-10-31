# M6 Android voice slice evidence — 31 October 2026

## Implemented locally

- Android `SpeechRecognizer` native channel with Indonesian `id-ID`.
- Visible 55-second recording timeout and explicit stop/cancel handling.
- Transcript is returned to Flutter as editable text; it is not submitted
  automatically and cannot write the ledger.
- The existing assistant Send button remains the only submission action.
- Microphone denial, unavailable recognition service, empty transcript and other
  recognition errors preserve the text/manual fallback.
- No application audio file is stored.
- Android manifest declares microphone permission and recognition-service query.

## Checks

| Command | Result |
| --- | --- |
| `dart format lib test integration_test` | PASS |
| `flutter analyze` | PASS; no issues |
| `flutter test` | PASS; 45 tests |
| `git diff --check` | PASS |
| Android APK build | Not confirmed on this host; local Gradle/JDK environment emitted Java/Gradle errors before producing an APK |

## Remaining gates

Physical-device Android permission/service/privacy validation, provider routing and
LLM evaluation, real FCM, persistent device rebind, and iOS voice remain outside
this local slice. The default recognition service may process audio remotely; the
app does not claim on-device processing or universal Google availability.
