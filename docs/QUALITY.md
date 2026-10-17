# Pemeriksaan dan bukti

## Yang dapat dijalankan sekarang
`python3 scripts/check_prep.py` (Windows `py -3 ...`): file/link integrity, valid
JSON structure, reference fixture arithmetic, NLP shape expectations. Tidak
menjalankan FastAPI/Flutter/Celery, tidak membuktikan correctness production.
`docker compose config --quiet` memvalidasi Compose bila Docker tersedia dan .env
diisi. Compose belum dieksekusi dalam lingkungan penyusunan paket ini.
Workflow `.github/workflows/preparation.yml` hanya menjalankan check_prep dan
bernama jelas. Agent harus menambah job aplikasi setelah scaffold, bukan mengklaim
CI preparation sebagai passing backend/mobile tests.

## Target commands setelah M0 (belum terpasang)
Dari backend: `uv sync --frozen`, `uv run ruff check .`, `uv run ruff format --check .`,
`uv run pytest`. Dari mobile: `flutter pub get`, `dart format --output=none
--set-exit-if-changed lib test`, `flutter analyze`, `flutter test`.
Pilih versi runtime/toolchain di M0, ubah ini menjadi commands aktual beserta
path, prerequisites dan test DB. Commit uv.lock/pubspec.lock untuk application.
Jalankan hanya checks yang relevan dulu, lalu required CI; tidak perlu mengulang
seluruh suite tanpa perubahan/risiko baru. Tidak mengarang coverage pass rate.

## Target suite yang bermakna
| Area | Kasus yang wajib dibuktikan ketika diimplementasikan |
| --- | --- |
| Domain money | Exact decimals, signed balances, zero/negative boundary, opening cutoff, local dates |
| Forecast | Delayed income, early expense, explicit recurrence, 31st/leap day, partial fulfilled schedule, prior actual not counted twice |
| Confirmation | No auto-write, valid/ambiguous/multiple, stale version, double tap, concurrent retry, modified body conflict |
| Scenarios | Purchase/expense reduction before/after ledger and assumptions identical |
| Isolation | Cross-owner read/update/delete/confirm, job/cache/device/history, logout/account switch |
| Alerts | Strict threshold boundary, resolve/reopen episode, duplicate task, cache invalidation, FCM fail with persisted warning |
| Notifications off | Denied initially and revoked later on Android/iOS; core flow and in-app warnings accessible |
| AI/STT | Malformed schema, hallucinated amount/date, input injection, timeout/rate/config error, no unapproved fallback, record->transcript->Send |
| Data lifecycle | Chat deletion keeps ledger, queued job can't resurrect deleted chat/account, temp audio removed on errors, backup restore respects deletions |
| Cost | Fake default, missing key no call, parallel reservation, cap exhaustion, retry/fallback counted |

## Fixtures
`tests/fixtures/financial_cases.json` adalah arithmetic oracle kecil untuk ledger
anchor + explicit dated remaining events, bukan seluruh recurrence implementation.
`tests/fixtures/nlp_cases.json` adalah evaluasi semantik sintetis, bukan statistik
akurasi model. Import sebagai data pada tests aktual M2-M6. Reference checker
menghitung ulang arithmetic oracle untuk mengecek kesalahan penulisan fixture;
produk tetap perlu dibandingkan dengan expected outcomes melalui public services.
Hitungan correctness jangan dipindahkan dari checker ke produk tanpa review.
Tambahkan tests baru untuk behavior nyata, bukan tests yang hanya menyalin kode.
