# Keputusan dan asumsi

CONFIRMED = eksplisit di sumber; DEFAULT = usulan teknik yang boleh dipakai untuk
local implementation dan dicatat bila diganti; OPEN = belum disepakati, jangan
klaim final. OPEN tidak menghalangi pekerjaan lain yang memakai interface/fake.
Current user instructions dapat memperbarui keputusan; catat asal dan dampaknya.

| ID | Status | Keputusan/batas |
| --- | --- | --- |
| D01 | CONFIRMED | Flutter Android+iOS, FastAPI, PostgreSQL, Redis, Celery Beat/Worker, OpenRouter, FCM; orchestrator shared Python module (diskusi), bukan service baru |
| D02 | OPEN | Mekanisme autentikasi dan identitas; M1 memilih standar dengan ownership tests, tidak memakai identitas palsu pada peserta |
| D03 | OPEN | Exact main/fallback LLM model IDs, provider allowlist dan policy; fake untuk sekarang |
| D04 | OPEN | Penyedia STT dan penanganan audio oleh provider/OS; aplikasi tidak menyimpan audio permanen |
| D05 | OPEN | Hosting final; Railway kandidat; tidak membuat akun atau membayar layanan sebagai bagian prep |
| D06 | DEFAULT | Aggregate IDR per akun, Decimal/NUMERIC, API strings, Asia/Jakarta baseline, strict threshold '<', horizon calendar; rincian FINANCIAL_RULES |
| D07 | OPEN | Definisi numerik cashflow deterioration, jadwal pemeriksaan, cooldown/snooze/quiet hours; tetap buat current/forecast warnings dan in-app fallback |
| D08 | DEFAULT | Modular monolith, direct provider adapters, uv/Python + pytest/Ruff, satu Flutter state approach sesudah inspeksi; dependency versions dipilih/locked M0 |
| D09 | OPEN | PIC teknis final, research_completed_at, research dataset retention, provider retention/privacy review, backup purge implementation |
| D10 | CONFIRMED | Batas rencana Rp1000000 untuk development+testing total; bukan realisasi, bukan tarif bulanan |
| D11 | DEFAULT | Nonpersistent what-if snapshot, revision/idempotency, outbox untuk warning delivery; policy runtime dipastikan sebelum M4/M5 |
| D12 | OPEN | Widget home-screen, multi-wallet, offline queue dan brand; widget opsional, lainnya bukan MVP yang disahkan |
| D13 | DEFAULT | PostgreSQL 17 dan Redis 7.4 official image tags hanya infra lokal; patch/digest dikunci M0 sebelum digunakan sungguhan |
| D14 | DEFAULT | Baseline actual setelah opening_at, partial occurrence allocations; legacy import belum ada, penanganan ambiguity meminta klarifikasi |

## Konflik/ketidaklengkapan yang ditemukan
- Diagram menampilkan orchestrator sebagai kotak terpisah; diskusi menegaskan modul
  Python. Batas proses aktual adalah API dan Celery Worker yang berbagi modul.
- Lampiran UAT menulis periksa transaksi 'yang dicatat'. Syarat confirm sebelum
  simpan di bab 2/3 tetap berlaku. Jangan auto-commit untuk meniru frasa lampiran.
- Skenario what-if ada di lampiran walaupun daftar empat fitur MVP ringkas tidak
  menyebutnya. Tetap masukkan R09; jangan ubah simulasi menjadi transaksi nyata.
- Footer UAT memiliki label RQ2; pengalaman evaluasi pada rumusan utama adalah RQ3.
  Ini isu konsistensi laporan, bukan alasan mengganti behavior produk.
- Jadwal/angka cooldown, auth, exact models dan STT belum tersedia. Skeleton/fake
  tetap dapat dibuat tanpa mengisi klaim palsu atau memaksa push permission.

## Rekam perubahan
Tambahkan: tanggal, ID, status baru, alasan, sumber keputusan, affected requirements,
migration/data impact dan checks. Jangan menimpa catatan confirmed dengan asumsi
agent. Label research hypothesis berbeda dari observed interview finding.
