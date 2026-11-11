> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Kalender, jam, penanda Jadwal dan skeleton

Tanggal:3 November2026. Perubahan UI sesuai permintaan pengguna, palet #641F2D
dan putih tetap dipakai. Tidak mengubah backend, ketentuan keuangan, kepemilikan,
atau kebutuhan konfirmasi. Tidak menambah dependensi atau memanggil provider.

## Perubahan

- `mobile/lib/ui/calendar_field.dart`: komponen kalender untuk tanggal saja,
  tanpa keyboard. Nilai API tetap YYYY-MM-DD; tanggal opsional bisa dikosongkan.
- `features/planning/planning_screen.dart`: kalender untuk tanggal pertama/akhir,
  cakupan, jatuh tempo dan pembelian simulasi. Pilihan tanggal simulasi membatalkan
  hasil simulasi lama sebagaimana input sebelumnya.
- `features/assistant/assistant_screen.dart`: kalender untuk tanggal draf serta
  awal/akhir periode ringkasan, kalender+jam untuk waktu efektif. Draf yang belum
  memiliki waktu harus menyelesaikan kedua pilihan sebelum nilainya diisi.
- `features/ledger/transaction_time_field.dart` dan `effective_time.dart`:
  kalender tanpa mode input teks dan dial jam24 jam tanpa keyboard. Saldo awal
  tetap tanggal saja, cutoff lama dipertahankan. Tanggal pada timestamp lama
  mempertahankan jam dan presisi; perubahan jam tetap mengikuti perilaku lama.
- `mobile/lib/ui/panels.dart`: UiSkeleton statis, ukuran penuh atau ringkas,
  dengan label aksesibilitas, tanpa placeholder nominal/transaksi palsu.
  Semua progress bar/spinner di ledger, asisten, planning, warning, auth,
  consent dan health diganti. Penguncian busy dan retry tetap berlaku.
- Jadwal: ikon upcoming pada profil dan label To Be Soon pada halaman Jadwal.
  Fitur dan data yang telah ada tetap tersedia.

## Pemeriksaan yang dijalankan

Dari `mobile`, Flutter3.44.0 / Dart3.12.0:

- `flutter test --no-pub --reporter expanded`: PASS110 tes,
  `tmp/calendar-skeleton-tests-verified.log`.
- Setelah kalender periode ringkasan terakhir diterapkan:
  `flutter test --no-pub test/assistant_test.dart test/calendar_skeleton_test.dart test/widget_test.dart --reporter expanded`:
  PASS20 tes, `tmp/calendar-skeleton-final-focused.log`.
- `flutter analyze --no-pub`: PASS, tidak ada masalah.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS55 berkas,0 perubahan.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`:
  PASS,17 render sintetis termasuk dialog kalender, dial jam dan loading nyata
  dari repository health yang menunggu. Log: `tmp/calendar-skeleton-preview.log`.
- `git diff --check` dan `python scripts/check_prep.py --workspace`: pemeriksaan
  whitespace/integritas, terpisah dari pengujian aplikasi.

Tes jam kini memilih angka melalui sentuhan pada dial, bukan mengetik ke keyboard
yang sudah dihapus. Ekspektasi timestamp, offset dan presisi tetap sama.
Tes baru mencakup batal, pilih dan hapus tanggal opsional, kontrol disabled,
layar sempit/teks besar, skeleton ringkas serta pembatalan jam pada draf kosong.
Helper integration disesuaikan: kalender dipilih melalui dialog; timestamp stabil
untuk skenario backend memakai fixture controller yang dinyatakan eksplisit.
Integration/device tests tidak dijalankan pada slice ini.

## Hasil dan batasan

Screenshot: `tmp/modern-*.png`, termasuk `modern-calendar.png`, `modern-clock.png`
dan `modern-loading.png`. Paket: `tmp/hebat-calendar-skeleton-2026-11-03.zip`.
Semua memakai data sintetis; bukan perangkat fisik. APK belum dibangun ulang.
Slice berikutnya: UAT Android untuk pemilih tanggal/jam, keyboard dan aksesibilitas.
