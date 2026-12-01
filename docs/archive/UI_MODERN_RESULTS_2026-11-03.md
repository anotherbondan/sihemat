> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Redesign UI berdasarkan referensi, 3 November 2026

## Ruang lingkup

Permintaan pengguna: tampilan modern seperti lima gambar referensi, tetap putih
dan merah bata, tanpa mengubah fitur. Pengguna mahasiswa membaca arus kas pada
layar ponsel di lingkungan terang; teks, nominal dan risiko harus mudah dibaca.
Implementasi memakai Geist dan shadcn_flutter yang sudah terpasang. Tidak ada
dependensi baru, perubahan API, perhitungan keuangan atau panggilan provider.

## Perubahan

- Header gradasi merah bata tua ke primary #A34832; teks putih dan panel konten
  putih dengan sudut atas28px. Input memakai netral hangat dan sudut16px.
- Beranda: saldo tercatat di header, kartu pemasukan/pengeluaran dengan hierarki
  nominal, tindakan tambah transaksi dan rincian periode yang tetap tersedia.
- Transaksi: ikon arah pada bidang lembut, nominal utuh satu baris, menu dan detail
  tetap dapat digunakan. Tata letak menumpuk saat teks diperbesar.
- Asisten: identitas percakapan lebih jelas, tombol contoh lembut dan composer
  berbentuk pil yang tetap memerlukan Kirim. Contoh hanya mengisi teks.
- Proyeksi: area grafik diberi warna ringan menuju garis nol. Titik harian,
  pemilihan tanggal, nilai persis, peringatan dan rincian/asumsi dipertahankan.
- Formulir, profil, jadwal, peringatan, persetujuan dan koneksi memakai bagian
  terbuka dengan jarak konsisten, menggantikan kotak di dalam kotak.
- Login memakai header identitas dan panel putih, dengan tombol Google yang sama.
- Empat tujuan navigasi tetap sama. Tidak menambahkan fitur perbankan, kontak,
  transfer, pemindai atau promo dari gambar referensi.

## Berkas utama

`mobile/lib/ui/theme.dart`, `panels.dart`; tampilan ledger/dashboard/transaction;
assistant, planning/chart, auth/consent, warnings dan health. Screenshot dihasilkan
oleh `mobile/tool/capture_ui_preview.dart`, tanpa backend atau kredensial nyata.

## Verifikasi

Dijalankan dari `mobile` dengan Flutter3.44.0 / Dart3.12.0:

- `flutter test --no-pub --reporter expanded`:106 tes PASS.
  Log: `tmp/ui-modern-tests-final.log`.
- `flutter analyze --no-pub`: PASS, tidak ada masalah.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS,52 berkas,0 perubahan.
- Verifikasi akhir setelah penyesuaian visual kecil menggunakan render dan tes
  dashboard/audit, termasuk teks besar, saldo negatif, navigasi dan konfirmasi:
  `flutter test --no-pub tool/capture_ui_preview.dart test/dashboard_test.dart test/ui_audit_test.dart --reporter expanded`.
  PASS16 tes termasuk render14 screenshot. Hasil dicatat pada
  `tmp/ui-modern-final-qa.log`.
- `python scripts/check_prep.py --workspace`: PASS, pemeriksaan integritas kit,
  bukan pengujian aplikasi. `git diff --check`: PASS.

Dalam pemeriksaan, dua jalur simulasi sempat gagal karena bagian formulir tidak
lagi memiliki Material lokal setelah panel diratakan. Material transparan lokal
dipulihkan;106 tes kemudian lulus tanpa melonggarkan tes. Nominal panjang dan
font tombol contoh juga diperiksa dan diperbaiki pada hasil render.

## Screenshot dan batasan

14 PNG berukuran780x1688, render Flutter pada viewport390x844 dengan data sintetis:
beranda, transaksi, asisten, proyeksi, profil, peringatan, saldo-awal, jadwal,
tambah-transaksi, tinjau-saldo, tinjau-transaksi, login, persetujuan dan koneksi.
Berkas: `tmp/modern-*.png`; paket: `tmp/hebat-ui-modern-2026-11-03.zip`.
Proyeksi ditampilkan setelah perhitungan oleh adapter pratinjau sintetis.
Persetujuan memakai contoh pemberitahuan yang diberi label, bukan teks peserta asli.
Tinjau tidak menekan konfirmasi atau menyimpan transaksi.

Ini bukan screenshot perangkat fisik atau bukti koneksi AI/live auth. APK tidak
dibangun ulang, tidak ada deployment. Slice berikutnya: review UI pada Android,
termasuk keyboard, area aman, nominal panjang dan pembesaran teks.

## Pembaruan warna dari gambar pengguna

Referensi warna berikutnya berukuran107x77 dan seluruh8239 pikselnya memiliki
RGB100,31,45 (#641F2D). Warna ini menggantikan primary #A34832 pada tema shadcn
dan Material, fokus input, tombol, navigasi aktif serta grafik. Header dan kartu
memakai shade gelap #4C1722; aksen lembut diselaraskan. Layout, bidang putih,
data dan perilaku tidak diubah.

Pemeriksaan ulang: `flutter analyze --no-pub`, pemeriksaan format52 berkas,
`git diff --check`, dan render14 halaman melalui
`flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`.
Log render: `tmp/ui-reference-red-preview.log`. Tes106 di atas adalah hasil
redesign sebelumnya, bukan pengulangan untuk perubahan palet ini.
Screenshot `tmp/modern-*.png` diperbarui dengan palet terbaru. Paket terbaru:
`tmp/hebat-ui-merah-referensi-2026-11-03.zip`. APK belum dibangun ulang;
langkah berikutnya tetap pemeriksaan tampilan pada Android.
