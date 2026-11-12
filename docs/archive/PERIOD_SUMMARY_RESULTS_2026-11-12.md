# Ringkasan periode dan klarifikasi pembelian — 12 November 2026

Perubahan lokal setelah rollout commit 228086e; belum deploy/build APK.
Mempertahankan dokumen rollout yang sudah ada di working tree.

## Perilaku

- Intent insight mengirim presentation summary v1 dari snapshot reconcile yang
  sama, memakai periode aktual; saldo tetap saldo tercatat pada acuan.
- Tiga angka utama ditampilkan sekali. Seluruh kategori (pemasukan/pengeluaran)
  tersedia dalam Rincian kategori tertutup; acuan/timezone berada dalam Dasar
  perhitungan. Data parsial/stale tetap terlihat.
- Riwayat lama tanpa presentation memakai formatter DTO tersimpan yang sama;
  tidak menulis ulang pesan atau menghitung saldo di Flutter.
- Pertanyaan tanggal: dua paragraf, dengan besok dan YYYY-MM-DD ditebalkan.
  Tidak mengulang contoh transaksi lengkap. Input invalid menampilkan rentang
  tanggal; pending context menghapus tanggal lama agar penggantian tanggal bekerja.
  Prefix klarifikasi dan expiry tetap kompatibel.
- Tidak mengubah endpoint, DTO, schema presentation, aturan finansial, ownership,
  ledger atau baseline. Tidak ada dependency baru.

## Checks aktual

Dari backend, `.venv/Scripts/python.exe`:

- `-m pytest -q`: 311 passed, 75 integration/auth-emulator skipped.
- Setelah menambahkan assertion tanggal out-of-range:
  `-m pytest tests/test_assistant_queries.py tests/test_assistant_presentation.py tests/test_assistant.py -q`:
  46 passed, 18 skipped. Assertion HTTP insight baru ada tetapi integration skipped.
- `-m ruff check .`: PASS.
- `-m ruff format --check app/services/assistant.py app/services/assistant_presentation.py app/services/assistant_queries.py tests/test_assistant.py tests/test_assistant_presentation.py tests/test_assistant_queries.py`: PASS.
- `-m app.export_openapi --check`: PASS.

Dari mobile:

- `flutter test test/assistant_test.dart test/structured_reply_test.dart test/period_summary_test.dart`:
  26 passed.
- `flutter analyze`: No issues found, setelah menambahkan capture test juga PASS.
- `dart format lib/features/assistant test/period_summary_test.dart`: selesai;
  rerun test file format tidak mengubah file.
- `flutter test test/period_summary_test.dart --dart-define=CHAT_CAPTURE_DIR=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/period-summary`:
  1 passed; capture collapsed/expanded, lebar 320 dp dan text scale 200%, actual
  Geist/MaterialIcons dimuat. Capture diperiksa; nilai negatif dan pecahan tetap
  terbaca, kategori tersembunyi sebelum dibuka, warning parsial terlihat.
- `git diff --check`: PASS.

## Batas dan slice berikutnya

Tidak menjalankan integration DB/auth emulator, live LLM, build/install atau deploy
pada slice ini. Tes capture adalah UI sintetis, bukan UAT perangkat.
Berikutnya: deploy backend perbaikan ini dan build/instalasi signed Android untuk
memverifikasi tampilan pada aplikasi pengguna.
