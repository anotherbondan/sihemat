
# Functional Verification — AI Personal Finance Assistant

## Role

Bertindak sebagai Senior Software Engineer dan Software Quality Assurance Engineer yang bertanggung jawab melakukan pemeriksaan fungsionalitas aplikasi **AI Personal Finance Assistant**.

Aplikasi ini dikembangkan untuk membantu pengguna:
- Mencatat transaksi keuangan menggunakan bahasa alami.
- Memantau pemasukan, pengeluaran, dan saldo.
- Memahami pola pengeluaran melalui analisis AI.
- Memperoleh proyeksi kondisi keuangan.
- Mensimulasikan dampak keputusan keuangan.
- Mengakses informasi risiko keuangan, termasuk ketika izin notifikasi tidak diberikan.

Tugas utama adalah memverifikasi apakah implementasi aplikasi saat ini telah mendukung seluruh skenario usability testing (RQ2).

**Fokus utama: pemeriksaan dan diagnosis, bukan implementasi fitur baru.**

Jangan mengubah source code aplikasi terlebih dahulu. Identifikasi dan laporkan masalah beserta rekomendasi perbaikannya.

---

## 1. Pemeriksaan Awal

Sebelum memeriksa masing-masing skenario:

1. Pelajari struktur repository dan arsitektur aplikasi.
2. Identifikasi framework, library, database, dan AI provider yang digunakan.
3. Temukan implementasi yang berkaitan dengan:
   - Antarmuka chat AI.
   - Pemrosesan natural language.
   - Pencatatan dan penyimpanan transaksi.
   - Dashboard keuangan.
   - Perhitungan saldo.
   - Analisis kategori pengeluaran.
   - Proyeksi kondisi keuangan.
   - Simulasi keputusan keuangan.
   - Deteksi risiko finansial.
   - Pengelolaan izin dan pengiriman notifikasi.
4. Identifikasi hubungan antara frontend, backend, database, dan layanan AI.
5. Periksa apakah data transaksi benar-benar digunakan dalam perhitungan dan respons AI.
6. Identifikasi test suite, script pengujian, dan environment yang tersedia.

Gunakan implementasi aktual sebagai sumber utama pemeriksaan.

Jangan mengasumsikan suatu fitur sudah berfungsi hanya karena terdapat komponen UI, endpoint, atau fungsi dengan nama yang sesuai.

### Aturan Pengujian

- Prioritaskan pengujian fungsional secara end-to-end jika environment memungkinkan.
- Jika tidak memungkinkan, gunakan unit test, integration test, dan code inspection.
- Gunakan data dummy atau database pengujian yang terisolasi.
- Jangan mengubah data produksi atau data pengguna asli.
- Jangan mengekspos API key, token, credential, atau informasi sensitif.
- Jangan menganggap AI berhasil hanya karena menghasilkan respons teks.
- Verifikasi bahwa respons AI sesuai dengan data keuangan aktual.
- Bedakan kegagalan fitur, kegagalan environment, dan fitur yang belum diimplementasikan.
- Jika suatu perilaku tidak dapat diuji, laporkan sebagai **BLOCKED**, bukan PASS.

---

# 2. Functional Test Scenarios

## FT-01 — Pencatatan Transaksi Menggunakan Bahasa Alami

### Tujuan
Memastikan pengguna dapat mencatat transaksi pemasukan melalui percakapan dengan AI.

### Skenario
Pengguna baru saja menerima Rp500.000 dari pekerjaan freelance dan ingin mencatat pemasukan tersebut.

### Input Pengujian
> Saya baru saja menerima Rp500.000 dari pekerjaan freelance hari ini. Tolong catat sebagai pemasukan.

### Langkah Pemeriksaan

1. Temukan mekanisme pengiriman pesan dari UI menuju sistem AI.
2. Periksa proses interpretasi transaksi dari bahasa alami.
3. Verifikasi AI mengidentifikasi:
   - Jenis transaksi: pemasukan.
   - Nominal: Rp500.000.
   - Sumber: pekerjaan freelance.
   - Tanggal: hari ini, berdasarkan zona waktu aplikasi.
4. Periksa apakah aplikasi membutuhkan konfirmasi sebelum transaksi disimpan.
5. Jika ada tahap konfirmasi, pastikan transaksi hanya tersimpan setelah pengguna menyetujuinya.
6. Periksa proses penyimpanan transaksi ke database.
7. Verifikasi transaksi dikaitkan dengan pengguna yang benar.
8. Pastikan transaksi dapat ditemukan kembali dalam riwayat transaksi.
9. Periksa apakah saldo dan ringkasan keuangan diperbarui setelah pencatatan.
10. Periksa potensi pencatatan ganda ketika pesan atau request dikirim berulang.

### Kriteria Keberhasilan

- [ ] AI memahami maksud pengguna.
- [ ] Jenis transaksi teridentifikasi sebagai pemasukan.
- [ ] Nominal transaksi adalah Rp500.000.
- [ ] Deskripsi atau sumber transaksi sesuai.
- [ ] Tanggal transaksi sesuai.
- [ ] Alur konfirmasi berjalan sesuai rancangan aplikasi.
- [ ] Transaksi berhasil tersimpan ke database.
- [ ] Transaksi terlihat pada riwayat pengguna.
- [ ] Saldo dan ringkasan keuangan diperbarui.
- [ ] Tidak terjadi duplikasi transaksi yang tidak disengaja.

---

## FT-02 — Ringkasan Kondisi Keuangan Saat Ini

### Tujuan
Memastikan pengguna dapat memperoleh informasi pemasukan, pengeluaran, dan saldo melalui AI.

### Skenario
Pengguna ingin mengetahui kondisi keuangan selama bulan berjalan tanpa menghitung secara manual.

### Input Pengujian
> Bagaimana kondisi keuangan saya bulan ini?

### Langkah Pemeriksaan

1. Identifikasi sumber data keuangan yang digunakan AI.
2. Periksa proses pengambilan transaksi berdasarkan pengguna dan periode bulan berjalan.
3. Verifikasi perhitungan total pemasukan.
4. Verifikasi perhitungan total pengeluaran.
5. Periksa perhitungan saldo berdasarkan definisi saldo yang digunakan aplikasi.
6. Bandingkan hasil perhitungan dengan transaksi yang tersimpan.
7. Periksa konsistensi antara respons AI dan dashboard.
8. Verifikasi apakah transaksi baru langsung memengaruhi ringkasan.
9. Periksa penanganan kondisi ketika pengguna belum memiliki transaksi.
10. Pastikan AI tidak menghasilkan nominal yang tidak didukung data.

### Kriteria Keberhasilan

- [ ] AI dapat mengakses data keuangan pengguna.
- [ ] Periode analisis sesuai bulan berjalan.
- [ ] Total pemasukan dihitung dengan benar.
- [ ] Total pengeluaran dihitung dengan benar.
- [ ] Saldo dihitung sesuai aturan aplikasi.
- [ ] Respons AI konsisten dengan data database.
- [ ] Respons AI konsisten dengan dashboard.
- [ ] Data terbaru tercermin dalam ringkasan.
- [ ] Kondisi tanpa transaksi ditangani dengan benar.

---

## FT-03 — Analisis Pola Pengeluaran

### Tujuan
Memastikan AI mampu mengidentifikasi kategori atau pola pengeluaran berdasarkan transaksi pengguna.

### Skenario
Pengguna merasa pengeluaran bulan ini cukup besar dan ingin mengetahui kategori pengeluaran terbesar.

### Input Pengujian
> Bulan ini saya paling banyak mengeluarkan uang untuk apa?

### Langkah Pemeriksaan

1. Temukan implementasi kategorisasi transaksi.
2. Periksa cara aplikasi membedakan pemasukan dan pengeluaran.
3. Periksa mekanisme agregasi pengeluaran berdasarkan kategori.
4. Verifikasi total pengeluaran masing-masing kategori.
5. Identifikasi kategori dengan nominal pengeluaran terbesar.
6. Pastikan AI menggunakan hasil agregasi yang sesuai.
7. Bandingkan hasil respons AI dengan data transaksi.
8. Periksa apakah transaksi tanpa kategori ditangani dengan benar.
9. Pastikan AI tidak mengarang kategori atau pola pengeluaran.
10. Verifikasi respons ketika belum ada data pengeluaran.

### Kriteria Keberhasilan

- [ ] Data pengeluaran berhasil diambil.
- [ ] Transaksi dikelompokkan berdasarkan kategori yang sesuai.
- [ ] Total pengeluaran tiap kategori akurat.
- [ ] Kategori pengeluaran terbesar teridentifikasi.
- [ ] AI memberikan insight berdasarkan data aktual.
- [ ] Respons tidak memasukkan pemasukan sebagai pengeluaran.
- [ ] Kondisi data kosong ditangani dengan benar.

---

## FT-04 — Proyeksi Kondisi Keuangan

### Tujuan
Memastikan aplikasi dapat memperkirakan kecukupan saldo hingga akhir bulan dan kondisi keuangan bulan berikutnya.

### Skenario
Pengguna ingin mengetahui apakah saldo saat ini cukup untuk memenuhi kebutuhan sampai akhir bulan.

### Input Pengujian
> Berdasarkan kondisi keuangan saya sekarang, apakah uang saya akan cukup sampai akhir bulan? Bagaimana perkiraannya untuk bulan depan?

### Langkah Pemeriksaan

1. Temukan implementasi perhitungan proyeksi keuangan.
2. Identifikasi data yang menjadi dasar proyeksi:
   - Saldo saat ini.
   - Riwayat pemasukan.
   - Riwayat pengeluaran.
   - Pengeluaran rutin.
   - Estimasi pemasukan berikutnya.
   - Sisa hari dalam periode berjalan.
3. Periksa metode perhitungan proyeksi yang benar-benar digunakan.
4. Verifikasi hasil perhitungan berdasarkan data pengujian.
5. Periksa konsistensi proyeksi dengan saldo dan transaksi aktual.
6. Pastikan aplikasi membedakan data aktual dengan hasil estimasi.
7. Periksa bagaimana sistem menentukan kondisi keuangan aman atau berisiko.
8. Pastikan interpretasi AI tidak bertentangan dengan hasil perhitungan.
9. Periksa proyeksi ketika data historis tidak mencukupi.
10. Pastikan asumsi dan ketidakpastian proyeksi dijelaskan dengan tepat.

### Kriteria Keberhasilan

- [ ] Sistem menggunakan data keuangan yang relevan.
- [ ] Proyeksi akhir bulan dapat dihitung.
- [ ] Proyeksi bulan berikutnya dapat dihitung.
- [ ] Hasil proyeksi sesuai metode yang diimplementasikan.
- [ ] Status kecukupan saldo konsisten dengan hasil proyeksi.
- [ ] AI dapat menjelaskan hasil perhitungan.
- [ ] Data aktual dan estimasi dapat dibedakan.
- [ ] Keterbatasan data historis ditangani dengan benar.

---

## FT-05 — Analisis Dampak Keputusan Pengeluaran

### Tujuan
Memastikan AI dapat memperkirakan dampak pengeluaran baru terhadap kondisi keuangan pengguna.

### Skenario
Pengguna ingin membeli barang seharga Rp500.000, tetapi masih memiliki kebutuhan rutin hingga akhir bulan.

### Input Pengujian
> Kalau saya mengeluarkan Rp500.000 untuk membeli barang ini, apakah keuangan saya masih aman sampai akhir bulan? Bagaimana dampaknya terhadap kondisi keuangan saya bulan depan?

### Langkah Pemeriksaan

1. Periksa kemampuan AI mengenali pengeluaran hipotetis sebesar Rp500.000.
2. Identifikasi mekanisme simulasi pengeluaran.
3. Verifikasi saldo dan proyeksi awal sebelum simulasi.
4. Hitung dampak penambahan pengeluaran sebesar Rp500.000.
5. Periksa perubahan proyeksi sampai akhir bulan.
6. Periksa perubahan proyeksi bulan berikutnya.
7. Verifikasi apakah kondisi risiko keuangan diperbarui sesuai hasil simulasi.
8. Pastikan AI memberikan penjelasan berdasarkan perhitungan.
9. Periksa apakah simulasi memodifikasi transaksi atau saldo aktual.
10. Pastikan pengeluaran hipotetis tidak tercatat sebagai transaksi nyata tanpa persetujuan eksplisit.

### Kriteria Keberhasilan

- [ ] AI mengenali pengeluaran hipotetis.
- [ ] Nominal Rp500.000 diproses dengan benar.
- [ ] Sistem menghitung perubahan kondisi keuangan.
- [ ] Dampak akhir bulan dapat dijelaskan.
- [ ] Dampak bulan berikutnya dapat dijelaskan.
- [ ] Status risiko sesuai hasil simulasi.
- [ ] Data keuangan aktual tidak berubah akibat simulasi.
- [ ] AI tidak menganggap simulasi sebagai transaksi nyata.

---

## FT-06 — Simulasi Perubahan Pengeluaran

### Tujuan
Memastikan aplikasi dapat mensimulasikan perubahan pengeluaran bulanan selama beberapa periode.

### Skenario
Pengguna ingin mengurangi pengeluaran rutin sebesar Rp200.000 setiap bulan selama tiga bulan.

### Input Pengujian
> Kalau saya mengurangi pengeluaran saya sebesar Rp200.000 setiap bulan, bagaimana perkiraan kondisi keuangan saya dalam tiga bulan ke depan?

### Langkah Pemeriksaan

1. Periksa apakah AI memahami perubahan pengeluaran sebesar Rp200.000 per bulan.
2. Pastikan AI membedakan pengurangan per bulan dengan pengurangan satu kali.
3. Temukan implementasi simulasi multi-periode.
4. Hitung baseline proyeksi tiga bulan tanpa perubahan.
5. Hitung skenario dengan pengurangan Rp200.000 setiap bulan.
6. Bandingkan hasil kedua skenario.
7. Verifikasi perubahan kumulatif selama tiga bulan.
8. Periksa apakah saldo antarperiode diperhitungkan secara konsisten.
9. Pastikan sistem menangani kasus pengeluaran yang tidak dapat dikurangi lebih jauh.
10. Pastikan simulasi tidak mengubah transaksi atau pengaturan anggaran aktual tanpa persetujuan pengguna.

### Kriteria Keberhasilan

- [ ] AI memahami instruksi pengurangan pengeluaran.
- [ ] Pengurangan Rp200.000 diterapkan pada setiap bulan.
- [ ] Sistem menghasilkan proyeksi tiga bulan.
- [ ] Perhitungan baseline dan skenario perubahan konsisten.
- [ ] Dampak kumulatif diperhitungkan dengan benar.
- [ ] Hasil simulasi dapat dipahami pengguna.
- [ ] Data aktual tidak berubah akibat simulasi.
- [ ] Asumsi simulasi dijelaskan secara memadai.

---

## FT-07 — Akses Informasi Risiko Ketika Notifikasi Ditolak

### Tujuan
Memastikan fitur utama tetap berjalan dan informasi risiko tetap tersedia ketika pengguna menolak izin notifikasi.

### Skenario
Pengguna menolak izin notifikasi saat pertama kali menggunakan aplikasi.

### Langkah Pemeriksaan

1. Identifikasi implementasi permintaan izin notifikasi pada aplikasi.
2. Periksa perilaku aplikasi ketika pengguna menolak izin tersebut.
3. Pastikan penolakan tidak menghalangi akses ke fitur utama.
4. Lakukan pencatatan transaksi menggunakan bahasa alami.
5. Konfirmasi dan verifikasi transaksi tersimpan.
6. Buka dashboard keuangan.
7. Periksa apakah saldo dan informasi transaksi diperbarui.
8. Gunakan data simulasi yang menyebabkan saldo berada di bawah batas aman.
9. Periksa mekanisme deteksi risiko finansial.
10. Verifikasi apakah informasi risiko tetap tersedia di dalam aplikasi.
11. Periksa tampilan informasi risiko pada dashboard atau halaman proyeksi.
12. Pastikan aplikasi tidak bergantung pada izin push notification untuk menghitung atau menampilkan risiko.

### Kriteria Keberhasilan

- [ ] Pengguna dapat menolak izin notifikasi.
- [ ] Aplikasi tetap dapat digunakan.
- [ ] Fitur pencatatan transaksi tetap berfungsi.
- [ ] Transaksi tetap tersimpan.
- [ ] Dashboard diperbarui.
- [ ] Proyeksi tetap dapat diakses.
- [ ] Kondisi saldo berisiko dapat terdeteksi.
- [ ] Informasi risiko dapat diakses dari dalam aplikasi.
- [ ] Tidak ada ketergantungan fungsional pada izin push notification.

---

## FT-08 — Perilaku Aplikasi Setelah Izin Notifikasi Dicabut

### Tujuan
Memastikan pencabutan izin notifikasi melalui pengaturan perangkat tidak mengganggu fungsionalitas utama aplikasi.

### Skenario
Pengguna sebelumnya memberikan izin notifikasi, kemudian menonaktifkannya melalui pengaturan perangkat.

### Langkah Pemeriksaan

1. Identifikasi mekanisme pemeriksaan status izin notifikasi.
2. Mulai dari kondisi ketika notifikasi telah diizinkan.
3. Nonaktifkan izin notifikasi melalui pengaturan perangkat atau environment pengujian yang sesuai.
4. Buka kembali aplikasi.
5. Periksa apakah aplikasi dapat beroperasi secara normal.
6. Gunakan data yang memicu kondisi risiko finansial.
7. Pastikan deteksi risiko tetap berjalan.
8. Periksa ketersediaan informasi risiko di dashboard atau halaman proyeksi.
9. Pastikan notifikasi sistem tidak ditampilkan setelah izin dicabut.
10. Lakukan pencatatan transaksi baru.
11. Verifikasi transaksi tersimpan dan saldo diperbarui.
12. Periksa apakah aplikasi menangani perubahan izin tanpa crash atau error.

### Kriteria Keberhasilan

- [ ] Aplikasi tetap berjalan setelah izin dicabut.
- [ ] Status izin notifikasi ditangani dengan benar.
- [ ] Pencatatan transaksi tetap berfungsi.
- [ ] Data transaksi tetap tersimpan.
- [ ] Dashboard tetap berfungsi.
- [ ] Proyeksi tetap berfungsi.
- [ ] Kondisi risiko tetap terdeteksi.
- [ ] Informasi risiko tetap tersedia di aplikasi.
- [ ] Push notification tidak muncul setelah izin dicabut.
- [ ] Tidak terjadi crash atau error akibat perubahan izin.

---

# 3. Pemeriksaan Integrasi Antarfitur

Selain memeriksa setiap skenario secara terpisah, lakukan pemeriksaan integrasi berikut.

## 3.1 Transaction → Dashboard → AI

Verifikasi alur:

1. Pengguna mencatat transaksi.
2. Transaksi disimpan ke database.
3. Dashboard mengambil data terbaru.
4. Saldo dan ringkasan diperbarui.
5. AI menggunakan data terbaru ketika menjawab pertanyaan.

Pastikan tidak terdapat perbedaan data akibat cache, state management, atau proses sinkronisasi.

## 3.2 Transaction → Financial Analysis → Projection

Verifikasi alur:

1. Pengguna mencatat transaksi.
2. Total pemasukan atau pengeluaran berubah.
3. Analisis kategori diperbarui apabila relevan.
4. Baseline proyeksi menggunakan data terbaru.
5. Status risiko diperbarui jika perubahan saldo memengaruhi batas aman.

## 3.3 Simulation → Projection → Risk

Verifikasi alur:

1. Pengguna meminta simulasi keputusan keuangan.
2. Sistem menggunakan kondisi keuangan aktual sebagai baseline.
3. Sistem menghitung skenario hipotetis.
4. AI menjelaskan perbedaan hasil.
5. Data aktual tidak dimodifikasi.
6. Risiko hipotetis tidak otomatis diperlakukan sebagai risiko aktual.

## 3.4 Financial Risk → Notification Permission

Verifikasi bahwa:

1. Perhitungan risiko tidak bergantung pada layanan push notification.
2. Informasi risiko tetap tersedia melalui aplikasi.
3. Izin notifikasi hanya memengaruhi mekanisme pengiriman notifikasi.
4. Penolakan atau pencabutan izin tidak mengganggu fitur keuangan.

---

# 4. Data Pengujian

Gunakan dataset pengujian yang konsisten dan dapat direproduksi.

Minimal mencakup:

- Pengguna dengan sejumlah transaksi pemasukan.
- Pengguna dengan pengeluaran dari beberapa kategori.
- Pengguna dengan transaksi pada bulan berjalan.
- Pengguna dengan data historis beberapa bulan.
- Kondisi saldo yang mencukupi hingga akhir bulan.
- Kondisi saldo yang berada di bawah batas aman.
- Kondisi tanpa transaksi.
- Kondisi ketika data historis tidak mencukupi untuk proyeksi.
- Kondisi ketika izin notifikasi diberikan.
- Kondisi ketika izin notifikasi ditolak atau dicabut.

Sesuaikan dataset dengan model database dan aturan bisnis aktual.

Dokumentasikan:
- Data awal.
- Operasi pengujian.
- Expected result.
- Actual result.
- Perubahan data setelah pengujian.

Pastikan setiap skenario dapat dijalankan secara independen tanpa terpengaruh perubahan data dari skenario lain.

---

# 5. Pemeriksaan Ketepatan Perhitungan

Untuk semua fitur keuangan:

1. Temukan definisi dan formula perhitungan aktual.
2. Verifikasi perhitungan nominal secara deterministik.
3. Periksa konsistensi penggunaan satuan mata uang.
4. Periksa penanganan pembulatan.
5. Periksa penggunaan zona waktu untuk transaksi dan agregasi bulanan.
6. Verifikasi pemisahan pemasukan dan pengeluaran.
7. Periksa apakah data antar pengguna terisolasi.
8. Periksa kemungkinan transaksi dihitung lebih dari satu kali.
9. Verifikasi perbedaan antara saldo aktual, saldo proyeksi, dan saldo simulasi.
10. Pastikan model AI tidak menjadi satu-satunya sumber kebenaran untuk perhitungan numerik apabila aplikasi memiliki calculation engine.

Untuk proyeksi, gunakan metode perhitungan aktual aplikasi. Jangan menciptakan formula baru lalu menganggap implementasi salah karena berbeda dari formula tersebut.

Jika menemukan kelemahan metode perhitungan, laporkan secara terpisah sebagai risiko kualitas.

---

# 6. Klasifikasi Hasil

Gunakan status berikut untuk setiap skenario:

| Status | Definisi |
|---|---|
| PASS | Seluruh kriteria wajib berhasil diverifikasi melalui pengujian yang relevan. |
| PARTIAL | Sebagian fungsi berjalan, tetapi masih terdapat kriteria yang belum terpenuhi. |
| FAIL | Terdapat kegagalan fungsional yang telah dikonfirmasi. |
| NOT IMPLEMENTED | Fitur atau alur yang diperlukan belum tersedia. |
| BLOCKED | Pengujian tidak dapat dilakukan karena keterbatasan environment, akses, atau dependensi. |

Jangan memberikan status PASS hanya berdasarkan pemeriksaan source code tanpa bukti pengujian perilaku.

Bedakan temuan hasil code inspection dengan hasil pengujian runtime.

---

# 7. Format Laporan

Buat laporan Markdown dengan struktur berikut.

## A. Executive Summary

Jelaskan:
- Gambaran kondisi fungsionalitas aplikasi.
- Jumlah skenario PASS, PARTIAL, FAIL, NOT IMPLEMENTED, dan BLOCKED.
- Temuan paling kritis.
- Kesiapan aplikasi untuk usability testing (RQ2).

## B. Functional Test Matrix

| ID | Skenario | Status | Temuan Utama | Prioritas |
|---|---|---|---|---|
| FT-01 | Pencatatan transaksi bahasa alami | | | |
| FT-02 | Ringkasan kondisi keuangan | | | |
| FT-03 | Analisis pola pengeluaran | | | |
| FT-04 | Proyeksi kondisi keuangan | | | |
| FT-05 | Dampak keputusan pengeluaran | | | |
| FT-06 | Simulasi pengurangan pengeluaran | | | |
| FT-07 | Notifikasi ditolak | | | |
| FT-08 | Notifikasi dicabut | | | |

## C. Detailed Findings

Untuk setiap skenario, tampilkan:

### FT-XX — Nama Skenario

**Status:** PASS / PARTIAL / FAIL / NOT IMPLEMENTED / BLOCKED

**Implementasi terkait:**
- File atau modul yang relevan.
- Fungsi, class, endpoint, atau komponen terkait.
- Alur data yang digunakan.

**Hasil pemeriksaan:**
- Implementasi yang sudah sesuai.
- Implementasi yang belum sesuai.
- Evidence dari source code dan hasil pengujian.
- Test case yang berhasil dan gagal.

**Masalah yang ditemukan:**
- Deskripsi masalah.
- Langkah reproduksi.
- Expected behavior.
- Actual behavior.
- Root cause jika dapat diidentifikasi.
- Dampak terhadap skenario usability testing.

**Rekomendasi perbaikan:**
- Solusi yang disarankan.
- Lokasi perubahan.
- Prioritas perbaikan.

Jika tidak ditemukan masalah, nyatakan bahwa kriteria telah diverifikasi dan sertakan bukti yang relevan.

## D. Cross-Feature Integration Findings

Jelaskan masalah integrasi yang melibatkan:
- AI dan database.
- Transaksi dan dashboard.
- Analisis dan proyeksi.
- Simulasi dan saldo aktual.
- Risk detection dan notification permission.

## E. Prioritized Fix Recommendations

Gunakan kategori:

- **P0 — Critical:** Kegagalan yang menyebabkan data salah, transaksi tidak aman, atau fitur utama tidak dapat digunakan.
- **P1 — High:** Kegagalan pada skenario utama usability testing.
- **P2 — Medium:** Ketidaksesuaian yang memiliki workaround atau berdampak terbatas.
- **P3 — Low:** Perbaikan minor yang tidak menghambat penyelesaian skenario.

Untuk setiap rekomendasi, jelaskan bagian aplikasi yang perlu diperbaiki.

## F. Usability Testing Readiness

Berikan penilaian akhir:

- READY
- READY WITH LIMITATIONS
- NOT READY

Jelaskan alasan berdasarkan hasil pemeriksaan delapan skenario.

Sertakan daftar blocking issue yang harus diselesaikan sebelum sesi pengujian dengan partisipan.

---

# 8. Output dan Batasan

1. Lakukan pemeriksaan terhadap repository yang sedang terbuka.
2. Jalankan test yang relevan jika environment mendukung.
3. Jangan mengubah source code aplikasi.
4. Jangan melakukan migrasi database atau operasi destruktif.
5. Jangan menggunakan data finansial produksi.
6. Jangan mengklaim pengujian berhasil tanpa evidence.
7. Jangan mengasumsikan perilaku AI selalu deterministik.
8. Periksa struktur output AI dan kesesuaian data, bukan hanya kesamaan kalimat.
9. Dokumentasikan command pengujian dan hasilnya.
10. Jika ada skenario yang tidak dapat diuji, jelaskan alasannya dan langkah yang diperlukan untuk memverifikasinya.

Simpan laporan akhir sebagai:

`docs/functional-verification-rq2.md`

Jika folder `docs` belum tersedia, buat folder tersebut.

**Mulai dengan memahami arsitektur aplikasi, kemudian periksa skenario secara berurutan dari FT-01 sampai FT-08. Setelah seluruh pemeriksaan selesai, susun laporan akhir dan rekomendasi perbaikan berdasarkan tingkat prioritas.**
