# Hasil verifikasi paket persiapan

Tanggal: 2026-10-17. Hasil ini berlaku untuk paket persiapan, bukan aplikasi.

## Dijalankan dan lulus
- `python3 scripts/check_prep.py` dari root paket: 30 required paths tersedia;
  tautan Markdown lokal valid; budget instruksi dan placeholder/fake defaults valid;
  semua JSON dapat diparse.
- 12 fixture finansial: current balance, minimum/ending next-30-day forecast dan
  current/forecast threshold flags cocok dengan reference arithmetic Decimal.
- 10 fixture NLP: bentuk partial expected output dan key alignment contoh draft
  diperiksa. Tidak mengukur akurasi, tidak memanggil LLM atau STT.
- Python checker dapat diparse dengan AST.
- `compose.yaml` dan workflow YAML dapat diparse; port infra loopback-only;
  workflow secara eksplisit hanya memeriksa preparation.
- Source SHA-256 dihitung dari berkas yang benar-benar disediakan.

## Batas verifikasi
- JSON Schema disediakan sebagai kontrak draft; validator standar lengkap,
  runtime DTO parity dan business validation dibuat pada M3.
- Docker tidak terpasang di environment penyusunan: tidak menjalankan container,
  `docker compose config`, migrasi, koneksi DB/Redis atau worker.
- Belum ada application scaffold: FastAPI/Flutter unit/integration/build/UAT belum
  dijalankan. iOS signing, permission behavior dan FCM delivery belum diuji.
- Tidak ada live model calls, token spending, provider selection, hosting atau deploy.
- Record ini bukan evidence usability, akurasi proyeksi, atau hasil penelitian.

## Besaran instruksi saat pengemasan
- Root AGENTS.md: 5647 bytes.
- backend/AGENTS.md: 1816 bytes.
- mobile/AGENTS.md: 1932 bytes.
- Ketiganya 9395 bytes; detail dokumen dibaca sesuai task, bukan semua setiap sesi.

## Langkah berikutnya
Mulai M0 menggunakan prompts/START.md pada repo developer, lalu catat exact checks
aplikasi yang benar-benar berjalan di docs/STATUS.md dan docs/QUALITY.md.

## Audit ulang pada komputer developer - 2026-10-17

Hasil di atas adalah catatan pengemasan; hasil lokal terbaru ada di
[docs/SETUP_AUDIT.md](docs/SETUP_AUDIT.md). `python scripts/check_prep.py` lulus
dengan 30 paths, 12 referensi finansial dan 10 bentuk kasus NLP. Compose config
lulus memakai `.env.example` dan password dummy sementara pada environment proses.
Python dan Compose tersedia pada sesi ini. `docker version` gagal menghubungi
engine; belum ada container atau DB/Redis connectivity check. Flutter/Dart version
dan `flutter doctor -v` dijalankan: Android licenses belum lengkap dan belum ada
Android device aktif. Belum ada application scaffold/tests/build. Tidak ada
provider calls, biaya API atau deployment.
