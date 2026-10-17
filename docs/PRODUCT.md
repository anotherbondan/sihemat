# Konteks produk

## Masalah dan pengguna
Mahasiswa Fasilkom UI yang mengelola uang sendiri dan memiliki sedikitnya satu
sumber pemasukan fluktuatif. Jumlah atau waktu penerimaan bisa tidak menentu.
Kekurangan dana saat kewajiban jatuh tempo tidak selalu berarti overspending.
Produk membantu memahami pola arus kas dan konsekuensi kemungkinan pengeluaran.
Nama aplikasi/brand final belum diputuskan; gunakan HEBAT sebagai label proyek.

## Alur minimum
- Registrasi/login, pemberitahuan penggunaan data, onboarding singkat.
- Data awal: saldo beserta waktu acuan; perkiraan jumlah/waktu/sumber pemasukan
  dan ketidakpastiannya; perkiraan pengeluaran rutin/terjadwal; batas aman;
  preferensi peringatan. Boleh bertahap/draft. Minta klarifikasi hanya untuk
  informasi yang dibutuhkan. Jangan mengarang jadwal agar layar terlihat lengkap.
- Target finansial dan riwayat tambahan bersifat opsional, dapat ditambah nanti.
- Input teks atau suara. Suara ditranskripsikan, ditinjau pengguna, lalu dikirim.
- AI mengusulkan draft; formulir menampilkan nominal, arah, waktu, kategori,
  sumber/uraian serta ketidakpastian untuk diperiksa. Simpan setelah konfirmasi.
  Manual mempunyai jalur penyimpanan terautentikasi sendiri dan tetap tersedia.
- Dasbor menampilkan saldo tercatat, pemasukan/pengeluaran periode dan kategorinya.
- Proyeksi bersyarat 30 hari, 3 bulan, 6 bulan, maksimal 1 tahun; tampilkan
  asumsi, tanggal acuan, data yang kurang dan keadaan kedaluwarsa.
- Tanya ringkasan/insight lewat percakapan, dengan angka dari backend.
- Simulasi pembelian atau perubahan pengeluaran menghasilkan skenario sementara.
  Tindakan menerapkan perubahan asumsi selalu terpisah dan dikonfirmasi.
- Peringatan di aplikasi tersedia terlepas dari izin push; push opsional.

## Prinsip UX
Gunakan Bahasa Indonesia, label uang/waktu yang jelas, bantuan bertahap dan
formulir yang bisa dikoreksi. AI mengusulkan wajib/fleksibel, pengguna menentukan.
Jangan menyimpulkan prioritas pengguna dari kategori transaksi. Tampilkan status
loading/error/offline, tombol coba lagi dan jalur manual saat LLM gagal.
Tidak perlu membuka izin mikrofon/push sebelum fitur yang relevan digunakan.
Widget layar utama merupakan kandidat, bukan syarat MVP lintas platform.
Tidak mengklaim offline sync: pencatatan authoritative memerlukan backend.

## Di luar cakupan awal
Akses rekening/mutasi bank otomatis, transfer uang, rekomendasi investasi,
pinjaman otomatis, pembukuan multi-currency, RAG/vector database dan eksekusi
keputusan oleh autonomous agents. Jangan menambah fitur ini karena terlihat umum
pada aplikasi finansial. Evaluasi riset adalah penggunaan awal 7 hari pada 5-6
partisipan; klaim penurunan overspending, kecemasan, atau kenaikan literasi objektif
belum didukung. SDG 4.7 adalah hubungan konseptual tidak langsung.
