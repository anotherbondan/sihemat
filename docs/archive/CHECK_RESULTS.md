> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Hasil verifikasi paket persiapan

## M0 application baseline — 2026-10-25

FastAPI/Flutter scaffolds and real local checks now exist. See
[M0 results](M0_RESULTS.md) for exact commands, 21 backend tests including
real PostgreSQL/Redis failures, 8 Flutter tests, Android debug build and one real
emulator/backend integration test. Hosted CI, iOS and participant release remain
unverified. Earlier preparation-only results below are historical snapshots.

## Delivery preparation update — 2026-10-25

Changed behavior: four focused delivery guides, confirmed user choices separated
from engineering defaults, warning predicates/timing, partial OpenAPI v0.2 handoff,
synthetic examples and preparation CI checks. No application code/release delivered.

Commands from repository root and observed results:

| Command | Result |
| --- | --- |
| `python scripts/check_prep.py` | Expected failure: existing private `.env`; not read or modified |
| `python scripts/check_prep.py --workspace` | PASS: 37 required paths, local links, instruction budget, fake defaults, JSON; 12 financial references and 10 NLP shapes |
| `python scripts/check_delivery_contract.py` | PASS: 5 authenticated design operations, local references, 10 success/error mappings |
| `python scripts/check_delivery_contract.py --validate-schemas` | PASS: 6 JSON Schemas, 12 synthetic payloads with format checks |
| `python -m unittest discover -s tests -p test_prep_safety.py` | PASS: 4 secret-file policy cases; isolated synthetic temp Git repositories |
| `git diff --check` | PASS; Git emitted LF/CRLF advisory messages, no whitespace errors |
| `git check-ignore mobile/android/test-release.jks mobile/android/test-release.keystore mobile/android/key.properties` | PASS: all three ignored; no signing keys generated |

Local installed jsonschema Draft202012Validator + FormatChecker also passed all
6 component schemas and 12 synthetic request/response payloads via inline Python
and the repeatable command above. No full OpenAPI validator, runtime DTO parity, multipart audio,
live provider evaluation or application tests were run. CI workflow edited but
hosted CI was not executed. No external services deployed or paid calls made;
actual account billing/remaining credit not inspected. Historical evidence follows.

Next slice: M0 runtime/infra audit and locked minimal backend/mobile baseline.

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
[docs/archive/SETUP_AUDIT.md](SETUP_AUDIT.md). `python scripts/check_prep.py` lulus
dengan 30 paths, 12 referensi finansial dan 10 bentuk kasus NLP. Compose config
lulus memakai `.env.example` dan password dummy sementara pada environment proses.
Python dan Compose tersedia pada sesi ini. `docker version` gagal menghubungi
engine; belum ada container atau DB/Redis connectivity check. Flutter/Dart version
dan `flutter doctor -v` dijalankan: Android licenses belum lengkap dan belum ada
Android device aktif. Belum ada application scaffold/tests/build. Tidak ada
provider calls, biaya API atau deployment.
