# Status implementasi

Diperbarui 2026-11-12: format chat lokal diperbaiki; tanpa build APK/deploy.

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
- Bukti hosted terakhir: [financial explanations 5 Nov](archive/FINANCIAL_REASONING_RESULTS_2026-11-05.md),
  commit 14e8a95; API/worker/satu Beat SUCCESS, HTTPS/auth smoke dan parity PASS.
  Bukan probe layanan saat ini atau bukti rollout perubahan 11 Nov.
- Bukti APK terakhir: [chat polish 4 Nov](archive/CHAT_ROOM_POLISH_RESULTS_2026-11-04.md),
  signed split release, ARM64 utama, versi 0.1.2/code2003; perubahan 11 Nov belum dibangun.
- Fresh release login, full physical-device/two-owner UAT, evaluasi live sintetis
  yang ditinjau, dan managed backup/restore/expiry belum lengkap.
- Backup Railway pernah ditolak karena memerlukan Pro; jangan anggap backup tersedia.
- Compose DB default 15432; bukti lokal terdahulu memakai override 15433.

## Slice berikutnya
Verifikasi kompatibilitas runtime lokal dan backend hosted sebelum rilis terbaru.
Urutan acceptance: [IMPLEMENTATION_PLAN](IMPLEMENTATION_PLAN.md).
Live calls, deployment, biaya dan instalasi memerlukan otorisasi tugas terkait.
Tidak ada klaim production-ready, akurasi prediksi atau keberhasilan penelitian.
