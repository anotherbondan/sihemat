> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Audit setup dan rencana tindak lanjut

Tanggal: 2026-10-17. Lingkungan: Windows, PowerShell, Asia/Jakarta.
Lingkup tugas: memeriksa setup dan merencanakan implementasi; belum membuat
scaffold, memasang dependencies, menerima lisensi SDK, atau menjalankan deployment.

## Kesimpulan

Folder ini adalah kit persiapan, belum aplikasi yang bisa dijalankan. Backend dan
mobile masing-masing baru berisi AGENTS.md. Tidak ada pyproject.toml, pubspec.yaml,
lockfile aplikasi, migrations, routes, atau application tests. M0 implementasi
belum dimulai; audit awalnya sudah dilakukan. M1-M7 tetap belum dimulai.

Temuan sesi ini menggantikan dugaan review sebelumnya bahwa Python dan Compose
tidak tersedia: keduanya ditemukan dan berhasil dipakai pada sesi ini.

## Bukti pemeriksaan lokal

| Pemeriksaan/perintah | Hasil aktual | Implikasi |
| --- | --- | --- |
| `git status --short`, `git rev-parse --show-toplevel` | Keduanya exit 128: bukan Git repository | Inisialisasi histori lokal pada M0; belum bisa review diff Git |
| `git --version` | 2.49.0.windows.1 | Git executable tersedia |
| `python --version`, `py -3 --version` | Keduanya Python 3.13.7 | Gunakan `python` atau `py -3`; jangan mengandalkan alias WindowsApps `python3` yang belum diuji |
| `python -m pip --version` | pip 26.0.1, Python 3.13 | pip tersedia |
| `Get-Command uv -ErrorAction SilentlyContinue`, `python -m uv --version` | Tidak ada executable pada PATH; modul tidak ditemukan | Siapkan uv pada M0 sebelum commands target backend |
| `python scripts/check_prep.py` | Exit 0: 30 paths, tautan lokal, defaults fake, parsing JSON; 12 referensi finansial; 10 bentuk kasus NLP | Hanya integritas kit dan referensi, bukan tes aplikasi atau evaluasi model |
| `docker --version` | 28.3.2 | Docker CLI tersedia |
| `docker compose version` | v2.39.1-desktop.1 | Compose tersedia |
| `docker compose --env-file .env.example config --quiet` | Exit 0 dengan password dummy sementara di environment proses | Konfigurasi valid; tidak membuat `.env` atau membuka koneksi DB |
| `docker version` | Exit 1: pipe `dockerDesktopLinuxEngine` tidak ditemukan | Docker Engine konteks desktop-linux belum dapat dihubungi; container belum dijalankan |
| `flutter --version` | Flutter 3.35.7 stable | SDK tersedia; belum ada proyek Flutter yang diuji |
| `dart --version` | Dart 3.9.2 | SDK tersedia |
| `flutter doctor -v` | Exit 0, tetapi ada masalah Android licenses dan Visual Studio | Exit 0 bukan bukti seluruh toolchain siap |

Flutter doctor mendeteksi Android Studio 2026.1.3, Android SDK 36.1.0 dan Java
bundled Android Studio 25.0.2. Beberapa lisensi Android belum diterima. Daftar
device hanya Windows, Chrome dan Edge; belum ada Android device/emulator aktif.
Visual Studio tidak terpasang; Windows desktop bukan target aplikasi ini sehingga
tidak perlu ditambahkan untuk M0. Build/signing iOS memerlukan macOS/Xcode terpisah.
Kompatibilitas Java/Gradle/Android plugin baru bisa dibuktikan setelah scaffold.
Versi di atas adalah hasil lokal, bukan rekomendasi versi terbaru atau versi final.

Validasi Compose dilakukan dengan perintah PowerShell berikut; password dummy
hanya untuk interpolasi konfigurasi dan nilai environment sebelumnya dipulihkan:

```powershell
$previousHebatDbPassword = $env:POSTGRES_PASSWORD
try {
    $env:POSTGRES_PASSWORD = 'hebat-compose-validation-only'
    docker compose --env-file .env.example config --quiet
    $hebatComposeExit = $LASTEXITCODE
} finally {
    $env:POSTGRES_PASSWORD = $previousHebatDbPassword
}
exit $hebatComposeExit
```

## Prioritas pelaksanaan

1. M0a: inisialisasi Git lokal, siapkan uv, pilih runtime Python yang sama untuk
   lokal/CI, dan catat pin toolchain. CI preparation saat ini meminta Python 3.12,
   sedangkan runtime lokal 3.13.7; ini belum diuji sebagai matriks kompatibilitas.
2. M0b: aktifkan Docker Engine, siapkan `.env` lokal dengan password tersendiri,
   validasi Compose lalu jalankan DB/Redis dan buktikan health/connectivity.
   Pin image/digest yang benar-benar dipakai sebelum mencatat baseline lulus.
3. M0c: scaffold backend minimal, dependency lock, health/readiness, fake adapter
   interfaces, dan checks nyata untuk jalur sukses serta dependency unavailable.
4. M0d: scaffold Flutter Android/iOS dengan UI Indonesia minimal yang mengakses
   health backend; tes loading/sukses/error. Terima lisensi melalui
   `flutter doctor --android-licenses` setelah pengguna meninjau syaratnya,
   lalu uji Android dengan perangkat/emulator. Build Android membuktikan
   kompatibilitas toolchain; iOS tetap menunggu lingkungan macOS/Xcode.
5. M0e: dokumentasikan fresh install, jalankan CI backend/mobile yang nyata,
   dan simpan exact results. Jangan menandai M0 penuh selesai bila bagian
   wajib masih blocked. Rincian acceptance ada di IMPLEMENTATION_PLAN.

Checker saat ini melarang keberadaan `.env` dan menelusuri berkas secara rekursif.
Pada M0, selaraskan mode pemeriksaan paket dengan workspace development yang
memiliki `.env`, `.venv` dan generated files; pertahankan verifikasi defaults dan
pencegahan rahasia masuk Git. Jangan menaruh password lokal di dokumen atau log.

## Urutan fitur setelah baseline lulus

| Tahap | Hasil yang dituju | Gate utama |
| --- | --- | --- |
| M1 | Auth dan ownership | Invalid/expired token ditolak; akun A tidak dapat membaca/mengubah data B |
| M2 | Transaksi manual terkonfirmasi sampai dashboard | Saldo exact, real DB constraints/idempotency, tanggal/owner benar, double tap aman |
| M3 | Input teks menjadi draft AI yang bisa dikoreksi dan dikonfirmasi; history | Fake dahulu; tidak ada auto-write; stale/duplicate/provider outage aman |
| M4 | Proyeksi dan simulasi | Deterministik, recurrence/double counting diuji, simulasi tidak mengubah baseline |
| M5 | Peringatan tersimpan dan lifecycle notifikasi | Warning tetap tersedia saat push ditolak/provider gagal; retry aman; D07 dicatat |
| M6 | Suara dan kesiapan provider eksternal | Transcript editable lalu Send; cleanup audio; keputusan privasi/model/biaya sebelum live |
| M7 | Kesiapan peserta dan UAT | Isolasi akun, consent, restore/purge, perangkat nyata, bukti UAT dan batasan |

Setiap tahap dikerjakan sebagai slice backend dan UI yang dapat direview, dengan
gate pada IMPLEMENTATION_PLAN dan QUALITY. Default LLM/STT/push tetap fake.
D02 auth diputuskan pada M1; D07 sebelum aktivasi kebijakan warning; D03/D04
sebelum integrasi live; D05/D09 sebelum penggunaan peserta. Keputusan tersebut
tidak dibakukan oleh audit ini. Belum ada estimasi durasi yang didukung kecepatan
implementasi atau ketersediaan perangkat.

## Batas pemeriksaan

Tidak ada API smoke, DB/Redis connectivity, migrations, backend unit/integration,
Flutter analyze/widget tests, Android/iOS build, Celery runtime, atau UAT yang
dijalankan karena aplikasi belum ada dan engine belum tersedia. Tidak ada live
provider calls, biaya API atau deployment. Satu slice berikutnya adalah M0a:
baseline Git/runtime/dependency tooling; setelah itu lanjut M0b-M0e sesuai gate.
