> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M0 verification — 25 October 2026

Windows / PowerShell / Asia/Jakarta. Working tree based on delivery preparation
commit 14f85dc; M0 code and evidence are committed together. This is developer baseline evidence,
not participant release, research outcome or financial correctness evidence.

## Implemented

Health-only FastAPI factory with validated settings and fake LLM/STT/push seams;
Psycopg/Redis sync probes with timeouts and cleanup; no ledger/auth/migration/worker.
Flutter Material 3 Indonesian health screen with HTTP/mock DTO parity, loading,
unavailable dependencies, offline/timeout/malformed errors and retry. No financial
arithmetic or provider call is performed. Real application CI and versioned runtime
health contract are separate from preparation checks/future domain contract.

Toolchain: Python 3.13.7, uv 0.13.1, Flutter 3.35.7/Dart 3.9.2; Gradle 8.12,
AGP 8.9.1, Kotlin 2.1.0; local Gradle daemon JDK 21.0.7. Docker 28.3.2,
Compose 2.39.1. Exact Python/Dart dependencies are in uv.lock/pubspec.lock.
PostgreSQL 17.11 and Redis 7.4.11 image digests inspected and pinned. Backend
tests use current Starlette TestClient with httpx2, per its official documentation.

## Commands and outcomes

| Location | Command | Actual result |
| --- | --- | --- |
| root | `docker desktop start` | Engine started |
| root | `docker compose config --quiet` | PASS |
| root | `docker compose up -d --wait db redis` | PASS after PostgreSQL host-port correction; both healthy |
| root | `docker compose ps` | DB loopback 15432, Redis loopback 6379 |
| root | `docker compose exec -T redis redis-cli ping` | PONG |
| backend | `uv sync --frozen` | PASS; also installed into fresh temporary UV_PROJECT_ENVIRONMENT |
| backend | `uv run pytest --run-integration` | 21 passed; repeated in fresh environment, 21 passed |
| backend | `uv run ruff check .` | PASS |
| backend | `uv run ruff format --check .` | PASS, 14 files |
| backend | `uv run python -m app.export_openapi --check` | PASS |
| backend | `uv run uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8000 --no-access-log` | Local server started |
| root | Python urllib GET `/api/v1/health/live` and `/api/v1/health/ready` at local server | Both 200; alive / ready, PostgreSQL and Redis up |
| mobile | `flutter pub get --enforce-lockfile` | PASS |
| mobile | `dart format --output=none --set-exit-if-changed lib test integration_test` | PASS |
| mobile | `flutter analyze` | PASS, no issues |
| mobile | `flutter test` | 8 passed |
| mobile | `flutter build apk --debug --no-pub --verbose` with local JDK/HTTP timeout overrides | PASS, 107.9s; debug APK produced |
| mobile | `flutter build apk --debug --no-pub` after integration test | PASS, 21.5s; restored normal app entrypoint APK |
| mobile | `flutter test integration_test/health_flow_test.dart -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000` with same overrides | PASS, 1 real-network test; Android -> API -> PostgreSQL/Redis and refresh |
| root | `adb -s emulator-5554 install -r mobile/build/app/outputs/flutter-apk/app-debug.apk` then `adb ... shell am start -n id.ac.ui.hebat/.MainActivity` | Install Success; normal app launched |
| root | `python scripts/check_prep.py --workspace` | PASS: 37 required files, local links, JSON/fake/secret policy; 12 financial refs, 10 NLP shapes |
| root | `python -m unittest discover -s tests -p test_prep_safety.py` | 6 passed |
| root | `python scripts/check_delivery_contract.py` | PASS: 5 future authenticated operations, 10 example mappings |
| root | Local PyYAML parse of Compose/preparation/application workflows | PASS (hosted CI not run) |

Real-infrastructure tests verify SELECT 1/PING through the app and each driver's
unavailable-port behavior, with the other service still up. Unit tests cover
liveness isolation, all readiness combinations, recovery, no raw exception/secret
response, invalid/live/production settings and network-free fake adapters. No
domain DB writes or schema constraints are tested at M0.

## Failures found and corrected

- Windows refused port 5432. Changed local/default PostgreSQL host port to 15432;
  root local .env only has infrastructure port/image pins updated, credentials
  unchanged. No existing database/volume removed.
- Generated Flutter template used a debug key for release. Removed that fallback;
  M0 builds debug only, participant signing remains unconfigured.
- Flutter test caught setState returning a Future on retry; fixed and all 8 tests pass.
- httpx raised a Starlette deprecation warning; switched test dependency to the
  officially documented httpx2, locked and reran successfully without warnings.
- First Android Gradle download stalled (launcher stopped after 543.7s, exit 1).
  Retry with process-local HTTP timeouts/verbose diagnostics succeeded in 107.9s;
  no global Flutter JDK change and no dependency cache/volume deletion.
- A shell-quoted SHOW server_version command failed; verified image binaries using
  `postgres --version` / `redis-server --version` and real client connectivity instead.

## Android and remaining limitations

Android licenses verified accepted, headless Medium_Phone_API_36.1 launched,
emulator-5554 initially reported boot completed (Android 16), but installation
failed because system-server/AppOps crashed after a snapshot restore and package/
activity services were missing. Cold boot restored services but installation then
failed with INSUFFICIENT_STORAGE (526 MiB free on existing AVD). No user apps/data
were deleted. Created isolated `HEBAT_M0_API_36_1` under ignored `tmp/m0-avds`,
using the already installed system image; 8 GiB data partition, 2 GiB RAM,
`-no-snapshot -no-window -no-audio -no-boot-anim`. Boot completed with package
service healthy and 6.8 GiB free. Subsequent integration required the graphics/
tooling correction below.
The first isolated AVD still hit a SurfaceFlinger graphics assertion. Installed
Command-line Tools 22.0 alongside existing 19.0; recreated only the disposable AVD
after verifying its resolved path under workspace tmp. Its target metadata changed
from incorrect `android-0` to `android-36.1`. Explicit SwiftShader and Vulkan
disabled stabilized SurfaceFlinger (PID stayed 612, no crash-buffer entries).
App installation and real-network integration test then passed. No original AVD
data reset. The working emulator setup uses:

```text
ANDROID_AVD_HOME=<repo>/tmp/m0-avds
avdmanager (cmdline-tools/22.0) create avd --name HEBAT_M0_API_36_1 --package system-images;android-36.1;google_apis_playstore;x86_64 --device pixel_2
config.ini: disk.dataPartition.size=8G
emulator -avd HEBAT_M0_API_36_1 -no-snapshot -no-window -no-audio -no-boot-anim -memory 2048 -gpu swiftshader -feature -Vulkan
```

SDK manager installed Command-line Tools 22.0 alongside 19.0; no automatic license
acceptance or global Flutter JDK setting change. New AVD generation emitted an
devices.xml lookup errors but exited 0; verified target metadata, package/activity
services, storage and actual app operation rather than assuming creation succeeded.
Debug APK build passed. iOS cannot build on this Windows host.
Physical device, release signing, Firebase, Railway and full MVP UAT remain pending.
No live provider calls or external spend; actual billing balances unknown.

Final normal-entry debug APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`,
180382475 bytes; SHA-256
`f0114af1e7319890abdfa4898cd36810c01b491afc30deb806a9bd9d39466759`.
This ignored local build artifact is not the signed participant release. Local
API/DB/Redis and isolated headless emulator are left running for developer review.
Normal-entry app screenshot captured at `tmp/m0-health.png` and visually inspected:
Indonesian labels, connected database/queue statuses and retry control visible
without clipping. Screenshot/build artifacts are local and ignored, not research data.

Next slice after baseline acceptance: M1 Firebase verification, persisted owner
profile and Google sign-in, with cross-owner and invalid-token tests.
