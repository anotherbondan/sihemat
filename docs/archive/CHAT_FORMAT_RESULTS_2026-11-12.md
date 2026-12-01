# Format chat — 12 November 2026

## Perubahan lokal

Renderer Flutter mengenali paragraf, judul #–###, bold, italic, escaped literals,
dan daftar bullet/bernomor dengan hanging indent/wrapping. Spacing paragraf 12 dp,
bagian 20 dp, item 6 dp; tinggi baris 1.5. Nilai terstruktur ditebalkan juga pada
layout stacked. Tampilan terstruktur tetap menjadi pilihan utama jika valid.

Template backend ringkasan/proyeksi/simulasi, evidence explanation dan draft review
memakai bagian, paragraf, daftar dan emphasis eksplisit. Label kategori/jadwal dan
pertanyaan provider di-escape. Prefix klarifikasi tanggal/jadwal tetap sama agar
pending-query continuation tidak berubah. Tidak mengubah API, kalkulasi, ledger,
konfirmasi atau data historis. Tidak ada dependency baru.

## Checks aktual

Dari backend, memakai `.venv/Scripts/python.exe` (uv tidak tersedia di PATH):

- `-m pytest tests/test_assistant_queries.py tests/test_financial_explanation.py tests/test_assistant_presentation.py tests/test_assistant.py -q`:
  **55 passed, 18 skipped**; skipped memerlukan DB/Redis integration.
- `-m ruff check app/services/assistant.py app/services/assistant_queries.py app/services/financial_explanation.py tests/test_assistant_queries.py tests/test_financial_explanation.py`: PASS.
- `-m ruff format --check` dengan lima path yang sama: PASS.
- `-m app.export_openapi --check`: PASS.

Dari mobile:

- `flutter test test/assistant_test.dart test/assistant_reply_test.dart test/structured_reply_test.dart`:
  **27 passed** sebelum penambahan capture opt-in.
- `flutter test test/assistant_reply_test.dart --dart-define=CHAT_CAPTURE_DIR=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/chat-format`:
  **3 passed** pada versi akhir; termasuk capture, spacing/gaya, layar 320 dp
  dan skala teks 200%, nilai negatif/pecahan serta escaped/malformed markup.
- `flutter analyze`: No issues found.
- `dart format --output=none --set-exit-if-changed lib/features/assistant test/assistant_test.dart test/assistant_reply_test.dart`: PASS;
  file capture diformat kembali setelah menambahkan font loader, tanpa perubahan.
- Root `git diff --check`: PASS.

Capture sintetis summary/projection/simulation/clarification di `tmp/chat-format/`
(ignored) diperiksa dengan font Geist aktual: hierarchy, bold, spacing dan daftar
terbaca. Capture adalah contoh renderer teks, bukan bukti backend live atau APK.
Capture awal memakai font test Ahem; dibuat ulang sebelum pemeriksaan akhir.

## Batas dan slice berikutnya

Markdown subset, bukan implementasi CommonMark lengkap; HTML tidak dieksekusi.
Riwayat polos tidak diberi bold secara otomatis. Tidak menjalankan DB integration,
live provider, build/deploy atau UAT perangkat. Slice berikutnya tetap audit
kompatibilitas hosted/client, lalu build Android dan verifikasi perangkat setelah
otorisasi rilis. Tidak ada klaim perubahan ini sudah ada pada APK terpasang.
