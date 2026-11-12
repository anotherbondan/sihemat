# Status implementasi

Diperbarui 2026-11-12: backend terbaru dideploy lewat CLI; tanpa build APK baru.

- Perbaikan lokal setelah deploy: [period summary/clarification](archive/PERIOD_SUMMARY_RESULTS_2026-11-12.md).
  Jalur insight terstruktur, kategori collapsible dan pertanyaan tanggal pendek;
  311 backend PASS/75 skipped, 26 Flutter focused PASS, analyzer bersih.
  Perubahan ini belum dideploy atau masuk APK.

- [CLI rollout 12 Nov](archive/CLI_DEPLOY_RESULTS_2026-11-12.md): commit 228086e,
  API/worker/satu Beat SUCCESS; HTTPS/readiness/auth dan full OpenAPI parity PASS,
  Celery ping satu node. Backend lokal 309 PASS, 75 integration/emulator skipped.

- [Chat formatting](archive/CHAT_FORMAT_RESULTS_2026-11-12.md): 55 backend PASS,
  18 integration skipped; 27 Flutter focused PASS dan 3 renderer/capture PASS.
  Analyzer/OpenAPI/lint bersih; capture sintetis dengan Geist diperiksa.

## Implementasi lokal
- Backend FastAPI modular bersama worker Celery; PostgreSQL/Redis/Firebase Google auth.
  Ledger exact, konfirmasi/idempotency, jadwal/alokasi, proyeksi dan simulasi read-only.
- Assistant: draft terpisah dari konfirmasi, history per akun, query deterministik,
  penjelasan berbasis bukti, ekstraksi Indonesia, dan display terstruktur.
- Flutter Material/Geist: ringkasan bulanan, ikon kategori, ambient warning,
  review transaksi dan perbandingan simulasi diperbarui 11 Nov.
- Warning tersimpan independen dari push/LLM. Android SpeechRecognizer:
  transcript editable → Kirim → review → konfirmasi. iOS belum diverifikasi.

## Bukti terpilih — historis, bukan rerun
- [Structured assistant](archive/STRUCTURED_ASSISTANT_RESULTS_2026-11-11.md):
  308 backend PASS, 75 DB/emulator skipped; 143 Flutter PASS, parity/analyzer clean.
- [Projection/review](archive/PROJECTION_REVIEW_RESULTS_2026-11-11.md):
  164 Flutter PASS; final 5 focused PASS; analyzer clean, capture sintetis diperiksa.
- [Transaction icons](archive/TRANSACTION_ICONS_RESULTS_2026-11-11.md):
  19 focused/capture PASS, analyzer clean; tanpa APK/deploy.
- [Monthly transactions](archive/MONTHLY_TRANSACTIONS_RESULTS_2026-11-11.md),
  [ambient warning](archive/AMBIENT_WARNING_RESULTS_2026-11-11.md),
  [schedule repair](archive/SCHEDULE_FIX_RESULTS_2026-11-11.md): bukti lokal per slice.

## Lokal, hosted dan APK berbeda
- Bukti hosted terakhir: [CLI rollout 12 Nov](archive/CLI_DEPLOY_RESULTS_2026-11-12.md),
  commit 228086e; API/worker/satu Beat SUCCESS, HTTPS/auth smoke dan full parity PASS.
  Pemeriksaan pada waktu rollout, bukan monitoring kontinu atau bukti device UAT.
- Bukti APK terakhir: [chat polish 4 Nov](archive/CHAT_ROOM_POLISH_RESULTS_2026-11-04.md),
  signed split release, ARM64 utama, versi 0.1.2/code2003; perubahan 11 Nov belum dibangun.
- Fresh release login, full physical-device/two-owner UAT, evaluasi live sintetis
  yang ditinjau, dan managed backup/restore/expiry belum lengkap.
- Backup Railway pernah ditolak karena memerlukan Pro; jangan anggap backup tersedia.
- Compose DB default 15432; bukti lokal terdahulu memakai override 15433.

## Slice berikutnya
Backend hosted sudah sesuai kontrak lokal pada rollout 12 Nov; lanjutkan pemeriksaan
dan build Android terbaru setelah tugas rilis diotorisasi.
Urutan acceptance: [IMPLEMENTATION_PLAN](IMPLEMENTATION_PLAN.md).
Live calls, deployment, biaya dan instalasi memerlukan otorisasi tugas terkait.
Tidak ada klaim production-ready, akurasi prediksi atau keberhasilan penelitian.
