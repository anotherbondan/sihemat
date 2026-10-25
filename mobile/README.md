# HEBAT mobile baseline

Flutter 3.35.7 / Dart 3.9.2. Android/iOS scaffolds; only the Indonesian backend
health screen is implemented. No sign-in or financial UI yet.

From mobile:

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter build apk --debug --no-pub
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Start PostgreSQL/Redis and FastAPI first (see [backend](../backend/README.md)).
Android emulator 10.0.2.2 maps to host loopback. For USB use
`adb reverse tcp:8000 tcp:8000` and API_BASE_URL=http://127.0.0.1:8000.
Host API stays loopback-only. Physical-device testing remains separate.

Real-network emulator test:

```sh
flutter test integration_test/health_flow_test.dart -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Mock/HTTP repositories use identical DTOs/interfaces. The app entry always uses
HTTP; fixed mock is test injection only. Loading, readiness, unavailable dependency,
network/timeout/malformed response and retry are covered. No financial arithmetic,
microphone or notification permissions are introduced.

Use JDK 21 with Gradle 8.12, AGP 8.9.1 / Kotlin 2.1.0. Android Studio on this host
exposes JDK 25. This process-local override selects the installed JDK 21 daemon
without changing global Flutter configuration:

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home="C:/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot"'
flutter build apk --debug --no-pub
```

Adjust to your installed JDK path. Local paths/signing material must stay untracked.
Debug Android manifest permits local HTTP; release keeps TLS defaults and requires
an explicit HTTPS API_BASE_URL. Release signing is deliberately unconfigured.
This is a developer debug APK, not the participant release. iOS build/signing
requires macOS/Xcode and is not validated on Windows.

On this host, a dedicated HEBAT emulator avoids the existing AVD's low storage and
bad snapshot. Use Command-line Tools 22.0 for API 36.1 AVD creation (19.0 produced
incorrect target metadata). Working cold-boot/graphics flags and exact outcomes
are in [M0 results](../docs/M0_RESULTS.md).
