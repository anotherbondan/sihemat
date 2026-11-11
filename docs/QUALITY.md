# Pemeriksaan dan bukti

Perintah di bawah tersedia di repo; bukan klaim sudah dijalankan pada versi saat
ini. Hasil aplikasi historis ada di [STATUS](STATUS.md) dan archive. Jalankan
checks relevan dengan perubahan; unit tests/emulator tidak menggantikan UAT.

## Integritas dokumentasi dan kontrak
- Root: `python scripts/check_prep.py --workspace` untuk .env lokal ignored/untracked;
  CI/packaging tanpa --workspace. Pemeriksaan tidak membaca isi .env, bukan full secret scan.
- Root: `python -m unittest discover -s tests -p test_prep_safety.py`.
- Root: `python scripts/check_delivery_contract.py`; opsi `--validate-schemas`
  memerlukan jsonschema terpasang. Ini kontrak desain/fixture, bukan runtime parity.
- Root: `git diff --check`. Preparation CI terpisah dari application CI.

## Checks aplikasi terpasang
Backend: `uv sync --frozen`, `uv run ruff check .`,
`uv run ruff format --check .`, `uv run pytest`,
`uv run python -m app.export_openapi --check`,
`uv run python -m app.evaluation.llm_eval` (fake, bukan akurasi live).
`uv run pytest --run-integration --run-auth-emulator` memerlukan DB/Redis dan
Firebase Auth Emulator; menggunakan isolated synthetic schemas. Jangan menunjuk
tes integration ke database peserta. Migrasi bukan test read-only: jalankan
`uv run python -m app.migrate` hanya pada environment tugas yang diotorisasi.

Mobile: `flutter pub get --enforce-lockfile`,
`dart format --output=none --set-exit-if-changed lib test integration_test`,
`flutter analyze`, `flutter test`, `flutter build apk --debug --no-pub`.
Emulator flows di mobile/integration_test memerlukan API/auth/DB lokal yang
sesuai; lihat README mobile/backend untuk commands, device dan port.
`.github/workflows/application.yml` berisi checks aplikasi; hosted CI memerlukan
bukti execution sendiri. Tidak membuat placeholder passing jobs.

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
| Cost | Fake default, missing key no call, durable exact usage, bounded reviewed fallback counted, no legacy budget blocking |

## Fixtures
`tests/fixtures/financial_cases.json` adalah arithmetic oracle kecil untuk ledger
anchor + explicit dated remaining events, bukan seluruh recurrence implementation.
`tests/fixtures/nlp_cases.json` adalah evaluasi semantik sintetis, bukan statistik
akurasi model. Import sebagai data pada tests aktual M2-M6. Reference checker
menghitung ulang arithmetic oracle untuk mengecek kesalahan penulisan fixture;
produk tetap perlu dibandingkan dengan expected outcomes melalui public services.
Hitungan correctness jangan dipindahkan dari checker ke produk tanpa review.
Tambahkan tests baru untuk behavior nyata, bukan tests yang hanya menyalin kode.


## Acceptance di luar unit tests
Reproducible named commit/config, migrated PostgreSQL dan dua-owner/concurrent
confirmation, exact calendar projections/scenario immutability, warning episodes
dan notification retry, physical denied/revoked/resume/restart, fresh signed
Google login/voice/FCM, reviewed live synthetic provider eval, isolated backup
restore/deletion replay/expiry dan research disclosure tetap membutuhkan bukti
masing-masing. Gunakan [UAT](UAT_CHECKLIST.md), [RQ2](SKENARIO_CHECK.md),
[rencana lanjutan](IMPLEMENTATION_PLAN.md). iOS memerlukan macOS/Xcode.
