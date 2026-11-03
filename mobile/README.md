# HEBAT mobile baseline

2 November feature update: active-screen simulations/coverage/allocations/history
controls restored; owner-bound navigation/logout, consent and account deletion,
visible55s native voice flow, persistent push binding and optional native FCM are
implemented. [Current evidence](../docs/MVP_RELEASE_RESULTS.md) and
[release instructions](../deploy/README.md) supersede historical absence statements
below. Physical-device Google/voice/FCM acceptance and signed release remain pending.

Flutter 3.44.0 / Dart 3.12.0 (same SDK as CI). Android/iOS scaffolds, Indonesian backend health,
Google login/profile/logout, opening review, manual confirm/edit/delete and dashboard
are implemented through M2. M4 adds confirmed schedules, explicit realization,
calendar projections and read-only scenarios; see docs/M4_RESULTS.md. Live Google
configuration and M5 warning preferences remain pending; onboarding is incomplete.
M3 adds Asisten: fake text -> correction -> review -> explicit confirm, backend
insight/history and confirmed history deletion; see docs/M3_RESULTS.md.

UI uses `shadcn_flutter 0.0.53` with light Zinc neutrals, brick-red primary
`#A34832` (including focus rings) and the Geist typeface.
This version supports the pinned SDK;0.0.54+ requires Dart3.13. Shared panels/cards
and main financial/assistant/planning actions use shadcn components. Native text
entry, pickers, menus and navigation share the same tokens through Material interop.
Synthetic phone previews: `flutter test tool/capture_ui_preview.dart` from mobile,
writing12 main/supporting screen screenshots to root `tmp/shadcn-*.png`. No account
or backend is used; the consent copy is explicitly synthetic preview text.

From mobile:

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter build apk --debug --no-pub
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Untuk memeriksa UI di laptop tanpa login atau backend, jalankan dari root repo:

```powershell
.\run_flutter_design.ps1
```

Mode ini memakai data sintetis lokal dan hanya aktif karena script meneruskan
`DESIGN_MODE=true`; build normal tetap menggunakan autentikasi dan backend.
Chrome/Edge dapat menampilkan seluruh UI, tetapi input suara native hanya aktif
di Android.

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

## M1 authentication

Google Sign-In 7.2.0 obtains the Google ID token. The documented Firebase REST
`accounts:signInWithIdp` exchange produces a Firebase ID token for the backend.
Only the refresh credential and UID persist in flutter_secure_storage 10.3.4:
Android Keystore-backed encryption / iOS device-only Keychain accessibility.
ID tokens stay in memory. Refresh rotates persisted credentials, checks UID,
serializes with logout, and retries an API 401 only once. Profile responses are
never cached across owners. Android application backup is disabled.

Default AUTH_MODE=disabled shows missing-config information and leaves public
health available. It creates no identity. For live builds provide PUBLIC project
API configuration (Firebase client API key is public project identification,
not a backend provider/service-account secret):

```sh
flutter run --dart-define=AUTH_MODE=firebase --dart-define=FIREBASE_PROJECT_ID=YOUR_PROJECT --dart-define=FIREBASE_API_KEY=YOUR_PUBLIC_FIREBASE_KEY --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_OAUTH_CLIENT --dart-define=API_BASE_URL=https://YOUR_BACKEND
```

Register package `id.ac.ui.hebat`, Android signing SHA-1/SHA-256 and OAuth Android
client in the same project; enable Firebase Google provider. Explicit server client
ID is used instead of generated google-services configuration. Restrict the public
API key to the required Firebase APIs; verify those restrictions with the actual
REST client before release. Private Admin credentials never enter Flutter.
iOS additionally requires GOOGLE_IOS_CLIENT_ID, URL scheme/Keychain capability
configuration in Xcode and native validation; none is claimed verified on Windows.

Local integration (start Firebase emulator, migrated DB and emulator-mode backend
on port 8001 per backend README):

```sh
flutter test integration_test/auth_flow_test.dart -d emulator-5554
```

Only this test supplies synthetic Google credentials; the normal emulator-mode
entry disables interactive sign-in. Emulator auth is rejected in release builds.
The test verifies profile fetch, actual platform secure-store restoration/refresh,
logout cleanup and a second owner. It does not exercise a live Google chooser.
Rebuild `flutter build apk --debug --no-pub` afterward to replace the test entry
APK with the normal app. See [M1 results](../docs/M1_RESULTS.md) for measured checks.

M2: `flutter test integration_test/ledger_flow_test.dart -d emulator-5554` uses
the same API8001/Auth Emulator setup (backend POSTGRES_PORT=15433 on this host).
It confirms opening balance, income/expense, edit/delete and a second isolated owner.
Money input uses exact decimal strings such as 25000.00; effective time uses ISO
8601 with visible offset and profile timezone. Repeated/uncertain saves retain the
same operation key and immutable body in memory; conflicts require reload/review.
Pending state is cleared on logout/account switch. App termination loses pending
UI state; users should reload and inspect the ledger before making a new operation.
No offline queue, voice on iOS, or live model/provider capability is claimed by
this build. Android voice input uses the device `SpeechRecognizer` service:
recording stops at 55 seconds, returns an editable transcript, and never submits
it until the user presses Send. Microphone denial/error falls back to text/manual
input; audio is not stored by the app.

M4 local Android integration uses the existing Firebase Auth Emulator on9099 and
the backend emulator configuration from backend/README.md with --port 8002 and
POSTGRES_PORT=15433. Run `flutter test integration_test/planning_flow_test.dart
-d emulator-5554` from mobile, then rebuild the normal debug APK. The integration
entry point uses synthetic accounts and no paid services; it is not a pilot build.

M3 integration: use the backend Auth Emulator configuration with --port 8003 and
POSTGRES_PORT=15433; run `flutter test integration_test/assistant_flow_test.dart
-d emulator-5554`. The fake banner is intentional; no live LLM/voice capability is
claimed by this build.

M5 local flow: Beranda -> Peringatan -> Tinjau preferensi -> Konfirmasi preferensi.
In-app warnings remain available with push off/denied/revoked. Native permission
read/request channels are wired; authenticated resume syncs status and refreshes an
open warning screen. Logout revokes the session device binding before clearing auth;
uncertain revocation can be retried. Preference saves do not change financial revision.

This build does not register FCM tokens or receive/display push. Permission-only
records cannot dispatch. Native iOS source remains unbuilt without macOS/Xcode.
Persistent device rebind, real FCM and OS delivery/deep-link checks remain M6 gates.
Android integration uses local Auth Emulator plus API8005 and host permission
handshakes in docs/M5_RESULTS.md. All fixtures are synthetic; this is not a pilot build.
