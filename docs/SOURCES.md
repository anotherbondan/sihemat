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
