# Status implementasi

Diperbarui 2026-11-17: 13 perbaikan Android UI lokal; hosted/APK release tetap 12 Nov.

- [Typography/chat release](archive/TYPOGRAPHY_CHAT_RELEASE_RESULTS_2026-11-12.md):
  311 backend PASS/75 skipped, 169 Flutter PASS, analyzer/lint/parity bersih,
  matrix 72 capture sintetis; representative captures diperiksa. API/worker/satu
  Beat SUCCESS, smoke/full OpenAPI/ping PASS. APK0.1.2 ARM64 code2005,
  signer sama; belum install/UAT perangkat.

- Perbaikan lokal setelah deploy: [period summary/clarification](archive/PERIOD_SUMMARY_RESULTS_2026-11-12.md).
  Jalur insight terstruktur, kategori collapsible dan pertanyaan tanggal pendek;
  311 backend PASS/75 skipped, 26 Flutter focused PASS, analyzer bersih.
  Perubahan ini ikut rollout typography/chat dan APK code2005 di atas.

- [CLI rollout 12 Nov](archive/CLI_DEPLOY_RESULTS_2026-11-12.md): commit 228086e,
  API/worker/satu Beat SUCCESS; HTTPS/readiness/auth dan full OpenAPI parity PASS,
  Celery ping satu node. Backend lokal 309 PASS, 75 integration/emulator skipped.

- [Chat formatting](archive/CHAT_FORMAT_RESULTS_2026-11-12.md): 55 backend PASS,
  18 integration skipped; 27 Flutter focused PASS dan 3 renderer/capture PASS.
  Analyzer/OpenAPI/lint bersih; capture sintetis dengan Geist diperiksa.

## Implementasi lokal
- [Android UI, 17 Nov](archive/ANDROID_UI_RESULTS_2026-11-17.md): 13 temuan
  pilihan diterapkan pada branch ui/android-selected-improvements; 189 Flutter
  PASS, analyzer/format bersih, 84 capture sintetis (matrix + tabel) dan
  representative visual review. Build debug PASS; pemeriksaan perangkat Android
  dilewati atas permintaan pengguna, sehingga UAT perangkat belum terbukti.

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
- Bukti hosted terakhir: [typography/chat 12 Nov](archive/TYPOGRAPHY_CHAT_RELEASE_RESULTS_2026-11-12.md),
  HEAD96f7270 plus working diff; API/worker/satu Beat SUCCESS, smoke/full parity PASS.
  Pemeriksaan pada waktu rollout, bukan monitoring kontinu atau bukti device UAT.
- Bukti APK terakhir: [typography/chat 12 Nov](archive/TYPOGRAPHY_CHAT_RELEASE_RESULTS_2026-11-12.md),
  signed split release, ARM64 utama, versi0.1.2/code2005; belum UAT perangkat.
- Fresh release login, full physical-device/two-owner UAT, evaluasi live sintetis
  yang ditinjau, dan managed backup/restore/expiry belum lengkap.
- Backup Railway pernah ditolak karena memerlukan Pro; jangan anggap backup tersedia.
- Compose DB default 15432; bukti lokal terdahulu memakai override 15433.

## Slice berikutnya
Perubahan UI 17 Nov memiliki APK debug lokal, tanpa instalasi atau rollout hosted.
Pemeriksaan perangkat Android dilewati atas permintaan pengguna pada tugas ini.
Slice berikutnya: review branch dan APK debug sebelum persiapan rilis terpisah;
acceptance perangkat/login/dua-owner/push-off tetap belum dibuktikan.
Urutan acceptance: [IMPLEMENTATION_PLAN](IMPLEMENTATION_PLAN.md).
Live calls, deployment, biaya dan instalasi memerlukan otorisasi tugas terkait.
Tidak ada klaim production-ready, akurasi prediksi atau keberhasilan penelitian.
