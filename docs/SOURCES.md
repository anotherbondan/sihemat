# Asal kebutuhan

Snapshot: 2026-10-17. Berkas disediakan user pada percakapan; full sources tidak
harus berada di repo. Nama/hashes di bawah mengidentifikasi snapshot, bukan versi
lain dengan nama mirip. PDF memiliki identitas penulis; context kit mengekstrak
kebutuhan produk saja, tanpa menyalin halaman identitas atau data partisipan.

## Sumber primer proyek
- `L1-SHE-A-HEBAT.pdf`
  SHA-256: `6cc34fe306b2ecba638728df562e78ec8e3d635d11ce5340920ea1820f64c5ad`
- `image(20261017-031024).png`
  SHA-256: `effb35e4edeaafef4ec48da94344ef8059649932bab468b818f1cbaf39141d0f`

| Bagian sumber (nomor halaman cetak) | Kebutuhan yang diturunkan |
| --- | --- |
| 1.1-1.5, hlm. 1-4 | Mahasiswa berpendapatan fluktuatif, dukungan keputusan, scope riset dan batas klaim |
| 2.1.2, hlm. 6-7 | Ketidakpastian pemasukan, threshold pengguna, horizon 30 hari/3/6/12 bulan |
| 2.1.3-2.1.4, hlm. 7-9 | Input teks/suara/manual, minimum onboarding, confirm draft/estimasi, optional push |
| 3.8.1, hlm. 30-32 | Flutter, FastAPI, PostgreSQL, Redis/Celery, OpenRouter, model masih kandidat, backend calculations, history, budget |
| 3.8.2, hlm. 32-34 | No permanent audio, owner-only data, chat deletion preserves ledger, operational purge <=30 hari setelah riset selesai, secrets/logs |
| Lampiran A, UAT hlm. 43-45 | NLP income 500000, monthly summary, category insight, forecast, purchase 500000, reduce 200000/month, push denied/revoked |
| Diagram arsitektur upload | Komponen API/DB/queue/scheduler/worker/orchestrator/FCM/OpenRouter dan arah komunikasi |
| Keputusan percakapan sebelumnya | Orchestrator shared Python module in FastAPI, bukan standalone microservice |

## Pemisahan fakta dan usulan
Decimal representation, opening cutoff, occurrence identity/partial allocation,
strict threshold '<', revision/idempotency, outbox, folder layout, Docker tags dan
check tooling adalah rekomendasi engineering paket, bukan kutipan laporan.
Semuanya diberi status DEFAULT di DECISIONS dan dapat ditinjau saat implementasi.
The 2026-10-25 user delivery plan resolves selected auth/model/STT/hosting,
warning timing/deterioration and research ownership. These are user decisions,
not statements newly discovered in the research PDF.

## User delivery plan — 2026-10-25

Source: plan supplied in the current implementation request. Deadline, team,
Android-first scope, provider selections/allowances, daily integration and warning
policies are recorded in DECISIONS and TEAM_WORKFLOW. UI tokens/API extensions
remain engineering defaults; neither plan nor guide proves a deployed service.

Official pages opened during this slice:
- [Railway plans](https://docs.railway.com/pricing/plans): pricing reference; verify aggregate service usage at deployment.
- [Firebase ID token verification](https://firebase.google.com/docs/auth/admin/verify-id-tokens): custom backend identity verification reference; SDK integration not yet implemented.
- [Selected OpenRouter model](https://openrouter.ai/google/gemini-2.5-flash-lite/pricing): model identifier reference; no synthetic live evaluation or measured application cost yet.
- [Cloud STT data logging](https://docs.cloud.google.com/speech-to-text/docs/v1/data-logging): provider settings review reference; this does not establish the eventual project's settings or API version.

No provider account, privacy setting, spending balance or credential was inspected.

## M0 implementation references — 2026-10-25

Opened official documentation before SDK integration:
- [FastAPI lifecycle](https://fastapi.tiangolo.com/advanced/events/): baseline has no persistent startup resource; factory avoids network at module import.
- [Psycopg basic usage](https://www.psycopg.org/psycopg3/docs/basic/usage.html): sync connections/cursor context cleanup and read-only probe.
- [Redis connections](https://redis.readthedocs.io/en/stable/connections.html): timeouts and client lifecycle; async example was consulted but sync baseline chosen.
- [Starlette TestClient](https://starlette.dev/testclient/): current TestClient prefers httpx2; installed/locked for tests after an observed httpx deprecation warning.
- [Flutter networking](https://docs.flutter.dev/cookbook/networking/fetch-data): http client/DTO/error UI.
- [Flutter integration tests](https://docs.flutter.dev/testing/integration-tests): real Android/backend integration test setup.
- [uv in GitHub Actions](https://docs.astral.sh/uv/guides/integration/github/): versioned setup and frozen dependency installation.
- [Android SDK package management](https://developer.android.com/tools/sdkmanager): installed Command-line Tools 22.0 alongside 19.0 to create correct API 36.1 AVD metadata; emulator CLI help supplied supported graphics flags.

Runtime versions and installed image digests are measured local evidence rather
than claims of latest available versions. No live LLM/STT/push SDK integrated.

## Rujukan teknis resmi yang diperiksa untuk prep
- https://developers.openai.com/codex/guides/agents-md
- https://developers.openai.com/codex/config-basic
- https://fastapi.tiangolo.com/tutorial/security/
- https://docs.docker.com/compose/how-tos/environment-variables/variable-interpolation/
- https://hub.docker.com/_/postgres
- https://hub.docker.com/_/redis

Ini bukan jaminan seluruh SDK/version/provider config terbaru. M0/integrasi wajib
memverifikasi API dan dependency yang benar-benar digunakan lalu mengunci versi.
Paket tidak mengubah PDF dan tidak menyatakan hasil wawancara/UAT sudah tersedia.

## M1 integration sources checked ? 25 Oct 2026

- [Firebase Admin token verification](https://firebase.google.com/docs/auth/admin/verify-id-tokens) and [session revocation](https://firebase.google.com/docs/auth/admin/manage-sessions): pinned Admin 7.7.0 verifies signatures/claims and checks user revocation/disabled status. Source inspection established SDK revocation comparison uses iat; tests exercise this behavior.
- [Firebase Auth Emulator](https://firebase.google.com/docs/emulator-suite/connect_auth): demo-project isolation, process emulator host and synthetic Google IDP JSON for local testing; no live Google chooser evidence.
- [Firebase REST auth](https://firebase.google.com/docs/reference/rest/auth): signInWithIdp Google credential exchange and securetoken refresh schemas. REST responses are transport data; backend still verifies Firebase ID token independently.
- [Flutter auth persistence](https://firebase.google.com/docs/auth/flutter/start): native SDK persistence is not configurable. Mobile uses REST plus explicit secure storage instead; no claim that native Firebase preferences are OS-backed secure storage.
- [Google Sign-In package](https://pub.dev/packages/google_sign_in) and [Android setup](https://pub.dev/packages/google_sign_in_android): initialized instance/authenticate and explicit serverClientId; actual project/package/signature configuration pending.
- [flutter_secure_storage 10.3.4](https://pub.dev/packages/flutter_secure_storage/versions/10.3.4): Android encrypted storage/Keystore, iOS Keychain, Android backup considerations. Platform store write/read/delete/restore tested on Android emulator; physical device and iOS remain unverified. Version 11.2.0 failed the pinned Dart 3.9.2 solver through win32 requiring Dart 3.10, so compatible 10.3.4 is locked.
- [Firebase client API keys](https://firebase.google.com/docs/projects/api-keys): public project configuration differs from backend credentials; live API restrictions still need project-specific verification.

Measured SDK compatibility failure: native firebase-auth 25.0.0 (via FlutterFire 7.0.1)
requires Kotlin metadata 2.4, while M0 uses Kotlin 2.1. Those mobile dependencies
were removed; no failed build is counted as passing. Local evidence is M1_RESULTS.

## M4 implementation evidence

M4 calculations and integration checks use synthetic fixtures, local PostgreSQL
15433 and the Firebase Auth Emulator. No new external SDK/provider integration was
introduced. Independent expected arithmetic is in contracts/examples/planning-v0.1.json;
actual commands/results and limits are recorded in M4_RESULTS.md. This is local
engineering evidence, not participant/research outcome evidence.

## M3 local evidence

No new provider SDK, external model integration or paid call was introduced.
Typed validation parallels contracts/transaction-draft.schema.json; the10 fixed fake
examples are checked against tests/fixtures/nlp_cases.json. Shared synthetic runtime
DTOs are in contracts/examples/assistant-v0.1.json and are consumed by backend and
Flutter tests. Real PostgreSQL and Auth Emulator evidence, exact commands and limits
are recorded in M3_RESULTS.md. This does not establish model accuracy, privacy of a
future provider, participant readiness or a research outcome.

## M5 integration references (checked26 Oct2026)

- [Celery periodic tasks](https://docs.celeryq.dev/en/main/userguide/periodic-tasks.html):
  single scheduler, timezone and Beat/worker separation; code pins stable5.6.3.
- [Android notification permission](https://developer.android.com/develop/ui/views/notifications/notification-permission):
  POST_NOTIFICATIONS, contextual request and granted/denied testing.
- [Apple notification authorization](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications):
  native permission seam only; iOS compilation/device evidence remains absent.
No live FCM SDK, provider retention or pricing is inferred from these references.

## Release integration references (checked 2 Nov 2026)

- [OpenRouter provider routing](https://openrouter.ai/docs/guides/routing/provider-selection):
  explicit `only`/`order`, fallback off, supported parameters, data collection/ZDR
  and maximum rates. Actual selected upstream privacy/rates remain unreviewed.
- [OpenRouter structured outputs](https://openrouter.ai/docs/guides/features/structured-outputs)
  and [usage accounting](https://openrouter.ai/docs/cookbook/administration/usage-accounting):
  request schema plus exact cost response; server still validates independently.
- [FCM HTTP v1](https://firebase.google.com/docs/cloud-messaging/send/v1-api):
  ADC/OAuth2 and data-only device-targeted requests. The installed Admin7.7.0
  HTTP client retries500/503 by default, so dispatch uses HTTP v1 once instead.
- [FCM Android client](https://firebase.google.com/docs/cloud-messaging/android/get-started)
  and [message reception](https://firebase.google.com/docs/cloud-messaging/android/receive-messages):
  token retrieval/rotation, messaging service and OS permission requirements.
- [Railway deployment](https://docs.railway.com/deployments),
  [healthchecks](https://docs.railway.com/deployments/healthchecks) and
  [configuration schema](https://railway.com/railway.schema.json):
  shared Docker build, role-specific start/pre-deploy commands and startup readiness.
  Configurations/builds are preparation; no hosted service or billing was inspected.

## Railway deployment references (checked 2 Nov 2026)

- [Infrastructure as Code](https://docs.railway.com/infrastructure-as-code) and
  [reference](https://docs.railway.com/infrastructure-as-code/reference): new
  services use IaC; legacy Config as Code ends1 Dec2026. Database helpers own
  provisioning, shared references require existing values, source may be omitted
  for CLI uploads, generated domains remain outside the authoring file.
- [Regions](https://docs.railway.com/deployments/regions): Singapore identifier
  `asia-southeast1-eqsg3a`; verify placement on the actual workspace after access.
- [CLI config](https://docs.railway.com/cli/config),
  [usage](https://docs.railway.com/cli/usage), and
  [cost controls](https://docs.railway.com/pricing/cost-control): redacted plans,
  explicit applies and workspace-level budget scope. CLI5.71.0 help additionally
  checked locally for `up`, `domain`, `down`, `init`, `login` and `config apply`.
- [Deployment reference](https://docs.railway.com/deployments/reference): default
  replacement startup may overlap; one Beat replica alone is not a lease.
- [Restart policy](https://docs.railway.com/deployments/restart-policy) and
  [Serverless](https://docs.railway.com/deployments/serverless): default On Failure
  and opt-in sleeping. Authenticated config readback normalizes those defaults
  to omitted fields and placement to multiRegionConfig; canonical authoring gives
  a no-change plan for the newly provisioned project.
- [Firebase Admin setup](https://firebase.google.com/docs/admin/setup): server
  service-account/ADC setup. Installed Admin7.7.0 locally accepts dictionary
  Certificate credentials, tested offline with generated synthetic keys. No live
  Firebase IAM permissions or provider delivery were verified.

## OpenRouter integration diagnostic evidence — 3 November 2026

- [OpenRouter Chat Completions reference](https://openrouter.ai/docs/api_reference/overview):
  POST `/api/v1/chat/completions`, Bearer auth, JSON messages and non-streaming
  response shape checked against the current adapter.
- [OpenRouter ZDR rules](https://openrouter.ai/docs/guides/features/zdr):
  account/guardrail rules cannot be weakened by request `zdr:false`; Google ZDR
  enforcement excludes AI Studio. Runtime HTTP404 explicitly named this conflict.
- [Gemini structured output limitations](https://ai.google.dev/gemini-api/docs/structured-output):
  schema complexity may cause HTTP400. A synthetic request reproduced this exact
  compiler rejection. Structural provider schema and typed enums were subsequently
  verified with HTTP200 plus unchanged full backend contract/domain validation.
- [DeepInfra inference privacy](https://deepinfra.com/privacy): reviewed the
  inference-data section before the user-selected fallback pilot. The request
  independently requires ZDR/no-training routing; no absolute retention guarantee
  is inferred for all provider features or legal/safety exceptions.
- Public OpenRouter models/endpoints API checked for current model IDs, supported
  parameters, provider tags and rates. [DeepSeek V4 Flash](https://openrouter.ai/deepseek/deepseek-v4-flash)
  was selected by the user; the pinned DeepInfra endpoint quoted USD0.09/0.18 per
  million input/output tokens. Synthetic pinned ZDR calls and an injected-primary-
  503/real-fallback test succeeded. These are integration observations, not an
  accuracy benchmark or permanent pricing claim.

## UI reference refresh — 2026-12-01
- User-attached L2-SHE-A-HEBAT.pdf, Library ID
  libfile_6148374987d88191a6a75a25471a8fef: Lampiran H, PDF pages99–100
  (printed94–95), labels for Beranda, Peringatan, Profil, Konfigurasi Saldo Awal,
  Proyeksi Saldo, AI Assistant, Jadwal and Transaksi.
- Relevant page text was read. Embedded-image reads returned asset pointers;
  PDF byte materialization failed with sandbox DNS restrictions. No claim of a
  pixel-level comparison with those original embedded mockups is made.
- Current Flutter source and newly rendered synthetic screenshots are the
  implementation evidence. See APPENDIX_UI_RESULTS_2026-12-01.md.
