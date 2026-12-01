> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# RQ2 functional follow-up ? 4 November 2026

Implements the approved8-task focus on top of6935fe5; preserves the earlier audit.
No deployment, provider call, database migration, APK build or installation.

## Behavior

- Tasks1?4 retain existing review/confirm, deterministic summary/category/forecast
  services. The exact original freelance sentence is now an additional fixed fake
  extraction example: income500000.00, freelance, server local date. This is not
  general NLP/live-provider accuracy. No arithmetic is delegated to the provider.
- Tasks5?6 persist pending simulation clarification in existing message JSONB.
  An owner/conversation-filtered latest-message lookup permits short replies
  such as besok or synthetic rent after reload.30-minute fixed expiry, cancellation,
  explicit new topics and invalid-response handling bound the context. No previous
  answer balance becomes authoritative. Current financial state is read under
  the existing service lock and revision contract. Context stores the original
  question so an invalid reply does not poison subsequent attempts.
- Purchase comparison now includes baseline and scenario month-end figures;
  reduction includes the third calendar month and cumulative delta. The existing
  domain engine remains authoritative and simulation remains read-only.
- Tasks7?8 retain permission-independent transaction/projection/risk services.
  Warning screen now observes lifecycle directly so standalone push-opened pages
  refresh on resume without relying on a changing route argument. Pending preference
  writes are preserved. Real OS permission/delivery still needs device acceptance.
- Legacy conversation fixture now distinguishes latest_only from cursor requests;
  test asserts both actual page requests. Capture tool uses Material Builder roots.

## Verification (Windows, Python3.13.7, Flutter3.44.0 / Dart3.12.0)

| CWD | Command | Actual |
|---|---|---|
| backend | `.venv/Scripts/python.exe -m pytest -q -m "not integration and not auth_emulator"` |240 passed,75 deselected,4.50s |
| backend | `.venv/Scripts/python.exe -m app.export_openapi --check` |PASS; no public schema change |
| mobile | `flutter test --no-pub --reporter compact` |129 passed,14s |
| mobile | `flutter test --no-pub test/assistant_test.dart test/warnings_test.dart --reporter compact` |20 passed after final pagination read assertion |
| mobile | `flutter analyze --no-pub` |No issues,3.0s |
| root | scoped Ruff check/format on changed Python source and query tests |PASS after formatting |
| root | `git diff --check` |PASS |

New backend checks cover original purchase/reduction questions with short replies,
three month-end comparisons, expiry/cancel/new-topic/malformed metadata, fresh
confirmed balance after financial change, and original freelance fake extraction.
Existing tests continue exercising exact money, partial realization, simulation
immutability, category totals, missing data, explicit transaction review/confirm,
idempotent UI retries, provider failures and account switches.

New Flutter checks cover short date reply via explicit Send without a confirmation
write, and standalone warning reload on lifecycle resume with no push dependency.
The former uses a fake backend response; it does not establish HTTP/DB integration.

A PostgreSQL integration regression was added for persisted pending context/reload,
short reply, replay, no ledger writes and cross-owner rejection. It is deliberately
not run: account_database fixture migrates and drops a disposable schema.75
excluded cases are not claimed as tested. Initial runs before the last test
additions had239/240 backend and127 Flutter passes; the final results above
supersede them. Intermediate Ruff/string formatting errors were corrected before
passing final checks.

## Remaining acceptance and next slice

All8 task statuses remain PARTIAL for full participant acceptance. Next run the
isolated PostgreSQL context/replay check with appropriate database authorization,
then the matching backend/APK physical8-task rehearsal. Include actual live-provider
extraction, confirmed transaction?dashboard?fresh answer, incomplete coverage,
no mutation across simulation tables and OS denied/revoked push suppression.
No predictive accuracy, usability success or deployment parity is inferred here.


## Subsequent user-requested Android build

After the implementation checks above, the user requested a build. From mobile,
with process-local JAVA_HOME/PATH and GRADLE_OPTS using jbr-21.0.11:
`flutter build apk --release --split-per-abi --dart-define-from-file=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/mobile-release.json`
PASS; Gradle101.5s. Existing participant configuration and release signer retained.
Existing Gradle/AGP/Kotlin future-compatibility warnings remain; no dependency upgrade.
No test/analyzer rerun for this build; the implementation checks above remain the
separate evidence. No backend deployment or device installation.

Artifacts in build/releases, each with adjacent SHA-256:

| APK | Bytes | SHA-256 |
|---|---:|---|
| hebat-0.1.2-20261104-rq2-arm64.apk |21124478|a4e9cc8ea306cfa8272f32203b9caa0bc6a9bc4b759408da842103f82412da6a|
| hebat-0.1.2-20261104-rq2-arm32.apk |18815714|e4feded979b3c4ab20f006afc7b1214c90a052c550f161d087e9fe45652286b7|
| hebat-0.1.2-20261104-rq2-x86_64.apk |22647130|6a3613e94a169603d4fd6bc26ecc613500ef3cf5d63c38a64204997b6fdd848b|

Conventional hebat-release.apk/hebat-release-arm64.apk are copies of ARM64;
hebat-release-arm32.apk and hebat-release-x86_64.apk updated too.
`apksigner verify --verbose` on main APK PASS, v2 signature, one signer.
`aapt dump badging`: id.ac.ui.hebat, versionName0.1.2, actual versionCode2003,
minSdk24, targetSdk36, native-code arm64-v8a. These are measured APK metadata,
not an inference from pubspec version. Backend clarification changes require the
matching backend rollout; APK rebuilding alone does not activate them on hosted API.


## Subsequent authorized Railway rollout

User subsequently requested deployment. API, worker and one Beat are now SUCCESS;
final health/dependency/auth smoke and exact OpenAPI parity PASS. Schema unchanged,
API pre-deploy reports no migrations applied. Manual backup refused (Pro required).
See [RQ2_RAILWAY_RESULTS_2026-11-04](RQ2_RAILWAY_RESULTS_2026-11-04.md) for IDs,
source manifest and limits. Earlier no-deployment statements describe the earlier
implementation/build steps. Device/provider/authenticated8-task UAT remains separate.
