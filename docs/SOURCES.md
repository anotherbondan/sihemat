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
Model exact IDs, auth, STT, hosting, timing/cooldown/deterioration dan PIC tetap OPEN.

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
