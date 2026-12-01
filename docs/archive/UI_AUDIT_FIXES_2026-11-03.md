> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Audit dan perbaikan 12 tampilan HEBAT

3 November 2026. Permintaan pengguna: periksa setiap screenshot, tentukan
kekurangannya, lalu langsung perbaiki. Skill Impeccable dipakai untuk pemeriksaan
hierarki, konsistensi, aksesibilitas dan tata letak. Ini audit render Flutter,
bukan hasil penelitian atau sertifikasi aksesibilitas perangkat.

Kriteria selesai: semua12 tampilan diperiksa sebelum/sesudah; masalah yang jelas
diperbaiki; data keuangan tetap berasal dari backend; alur konfirmasi dan retry
tetap bekerja; screenshot baru dan hasil pemeriksaan tersedia.

| Tampilan | Temuan | Perbaikan/keputusan |
| --- | --- | --- |
| Beranda | Indikator tujuan aktif kurang tegas; perataan tombol tidak konsisten. | Tujuan aktif merah bata dan semibold; aksi utama rata tengah. Hierarki saldo yang sudah jelas dipertahankan. |
| Transaksi | Ikon Proyeksi sangat tipis; status tab aktif kurang jelas. | Ikon grafik lebih terbaca dan konsisten; tab aktif tegas. Nominal, menu dan aksi tambah tetap mudah dijangkau. |
| Asisten | Keadaan kosong berupa kartu instruksi yang kaku, tanpa titik awal yang jelas. | Sapaan singkat dan contoh catatan yang hanya mengisi composer. Input pill/kirim eksplisit tetap dipertahankan. |
| Proyeksi | Istilah baseline/basis teknis, keterangan panjang, status risiko berada setelah grafik. | Judul Perkiraan saldo, status/masalah data sebelum grafik, legenda dan bantuan sentuh dipersingkat. Asumsi/tabel tetap dapat dibuka. |
| Saldo awal | Pecahan .00 pada prefill rupiah utuh dan petunjuk panjang; tombol muat ulang bersaing dengan tinjau. | Prefill utuh/pecahan lokal tanpa pembulatan, label Rp terlihat, petunjuk ringkas, reload hanya saat relevan. |
| Tambah transaksi | Prefiks Rp hilang saat kosong; tanggal/jam bertumpuk walau masih muat berdampingan. | Label nominal selalu mengambang; pemilih tanggal/jam responsif, kembali bertumpuk pada layar sempit/teks besar. |
| Jadwal | **P1:** objek API, enum Inggris dan null tampil langsung, bukan informasi yang dapat dipahami. Judul halaman tidak sesuai. | Kartu berisi sumber, nominal, pengulangan, tanggal, kategori dan ketidakpastian. Kelengkapan dilokalkan; identitas teknis tersembunyi dari ringkasan. Judul mengikuti tab tanpa membuang state. |
| Peringatan | **P1:** navigasi lama lima tujuan tidak konsisten dan satu tujuannya tidak berfungsi; header ganda dan tanggal ISO. | Satu app bar, tombol kembali/refresh yang berfungsi, tanggal akun yang terbaca; kartu risiko, izin dan preferensi dikelompokkan. Preferensi tetap perlu tinjau/konfirmasi. |
| Profil | Revisi finansial/debug di permukaan, aksi tanpa pengelompokan, reload berulang. | Status akun dan menu data keuangan berikon/subjudul; satu logout dan refresh di header, tidak saat mengedit. |
| Login | Jarak dan judul terlalu besar; logo Google tidak muncul pada capture. | Skala/jarak lebih ringkas. Capture menunggu asset selesai dimuat; aset Google asli tidak diganti. |
| Persetujuan | Paragraf panjang tanpa pengelompokan; checkbox jauh dari awal kalimat; banner debug di capture. | Pemberitahuan dan privasi dipisah; checkbox di kiri. Semua isi/persetujuan eksplisit dipertahankan. Banner capture dimatikan. |
| Koneksi | Blok abu-abu lama, heading HEBAT generik dan warna tombol tidak konsisten. | Halaman status layanan bertema shadcn, ikon+teks status dan retry primary. Menjelaskan bahwa status AI diperiksa terpisah. |

## Implementasi dan batas makna

- Perubahan di fitur planning, warnings, ledger, assistant, auth/consent, health,
  shared theme/panels dan alat capture. Tidak ada perubahan backend/kontrak API.
- Schedule summary mempertahankan versi, tanggal efektif bila tersedia, status
  berhenti dan ketidakpastian. Tidak menebak tanggal yang hilang atau menghitung
  ulang nominal. Default date-only opening cutoff tetap sama dengan slice sebelumnya.
- moneyForEditing hanya mengubah bentuk string (.00 dihilangkan pada prefill,
  titik pecahan menjadi koma); review mengembalikan bentuk kanonis. Nol, negatif
  dan nilai maksimum tetap diuji tanpa float/pembulatan.
- Denied push tetap tidak menutup peringatan. Tombol kembali/refresh preferensi
  tidak mengabaikan operasi simpan yang belum terkonfirmasi.
- Konten notice, retensi, persetujuan dan batas akses tidak diedit; hanya dikelompokkan.
  Refresh notice dapat dipasang di atas Navigator, sehingga label semantik tetap
  tersedia saat Overlay tooltip tidak ada.
- Chip contoh tidak membuat percakapan/pesan/transaksi. Enter dan typing tetap
  tidak mengirim; draft tetap membutuhkan konfirmasi terpisah.

## Verifikasi

Dari mobile, Flutter3.44.0/Dart3.12.0:

- `flutter analyze --no-pub`: PASS, tidak ada masalah.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS,52 file,0 perubahan.
- `flutter test --no-pub --reporter expanded`: **PASS,106 tests**.
  Tambahan: format prefill uang round-trip, jadwal tanpa objek mentah, warning
  single-header/back action, chip tidak mengirim, warning320px pada skala teks1.8.
- Pemeriksaan awal menemukan tiga integrasi yang perlu dibetulkan: jalur tab Jadwal
  harus tetap ada, ActionChip pada route terpisah membutuhkan Material ancestor,
  dan refresh notice di luar Navigator tidak boleh mengharuskan Overlay tooltip.
  Semua diperbaiki sebelum full suite lulus; assertion kepemilikan/konfirmasi
  tidak dihapus.
- Setelah guard refresh saat mengedit, targeted ledger/dashboard/audit suite
  PASS,21 tests; hasil dicatat pada log tmp/ui-audit-final-focused.log.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`:
  PASS,12 viewport sintetis390x844 dirender dan diperiksa ulang. Teks dan ikon
  memakai font asli, bukan placeholder test. Layout besar/teks besar diuji
  terpisah. Gambar sebelum audit disimpan sebagai tmp/audit-before-shadcn-*.png.
- Kontras token terukur: primary#A34832 terhadap putih **5.95:1**; muted#71717A
  terhadap putih **4.83:1**. Ini bukan klaim kepatuhan WCAG seluruh aplikasi.
- `git diff --check` dan preparation integrity diperiksa terpisah dari app tests.

Semua screenshot memakai data sintetis, termasuk contoh notice, bukan data akun.
Tidak ada panggilan AI berbayar, deployment, perubahan data nyata atau build APK.
Belum ada UAT TalkBack/keyboard perangkat fisik, pengukuran performa atau iOS.
Berikutnya: periksa di Android dengan keyboard/TalkBack, lalu rebuild APK.

Artefak baru: tmp/shadcn-*.png dan tmp/hebat-ui-audit-fixed-2026-11-03.zip.
