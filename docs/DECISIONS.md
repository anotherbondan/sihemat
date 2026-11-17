# Keputusan efektif

CONFIRMED berasal dari sumber/user; DEFAULT pilihan engineering; OPEN belum
disepakati. Jangan menyatakan default sebagai hasil penelitian. Riwayat lengkap:
[DECISIONS_HISTORY](archive/DECISIONS_HISTORY.md), bukan instruksi aktif.

| ID | Status | Keputusan/batas |
| --- | --- | --- |
| D01 | CONFIRMED | Flutter Android+iOS, FastAPI, PostgreSQL, Redis, Celery Beat/Worker, OpenRouter, FCM; orchestrator shared Python module (diskusi), bukan service baru |
| D02 | CONFIRMED | Google sign-in via Firebase Authentication; FastAPI verifies Firebase ID token and derives owner from verified UID; pilot identity access configured before release |
| D03 | CONFIRMED | Gemini Flash Lite / Google AI Studio primary melalui OpenRouter; fallback DeepSeek V4 Flash / DeepInfra fp8 maksimum satu attempt tambahan untuk availability failures saja, reviewed ZDR/no-training routing dan renewed notice. Application budget blocking dihapus 3 Nov; exact usage accounting tetap. |
| D04 | CONFIRMED | Android `SpeechRecognizer` default recognition service for the Android prototype, Indonesian `id-ID`; visible 55-second recording limit; no permanent application audio. Service availability, remote/on-device processing and retention must be disclosed; iOS voice remains a separate gate |
| D05 | CONFIRMED | Railway; target US$5/month, ceiling US$10/month across required services. Included usage credit is not unlimited usage. Credentials/billing provisioning owned by user |
| D06 | DEFAULT | Aggregate IDR per akun, Decimal/NUMERIC, API strings, Asia/Jakarta baseline, strict threshold '<', horizon calendar; rincian FINANCIAL_RULES |
| D07 | CONFIRMED | Confirmed financial change creates new 30-day shortfall or earlier first breach, comparing complete old/new forecasts at identical as_of and threshold. Recompute on relevant confirmed changes and daily 08:00 WIB; persist immediately; push new/reopened episodes only, at most once/type/24h; quiet 21:00-08:00 WIB and recheck before delivery. No snooze UI in initial pilot |
| D08 | DEFAULT | Modular monolith, direct provider adapters, uv/Python + pytest/Ruff, satu Flutter state approach sesudah inspeksi; dependency versions dipilih/locked M0 |
| D09 | CONFIRMED / OPEN | Research owner: user, supported by backend developer; participant contact Rasyad, rasyad.zulham@ui.ac.id (confirmed 2 Nov). No raw app-data research exports. Operational app data/team backups and separately stored questionnaire/interview materials each have a maximum30-day retention after declared study completion. Actual completion date, provider privacy review and hosted purge/backup evidence remain OPEN |
| D10 | CONFIRMED | Batas rencana Rp1000000 untuk development+testing total; bukan realisasi, bukan tarif bulanan |
| D11 | DEFAULT | Nonpersistent what-if snapshot, revision/idempotency, outbox untuk warning delivery; policy runtime dipastikan sebelum M4/M5 |
| D12 | OPEN | Widget home-screen, multi-wallet, offline queue dan brand; widget opsional, lainnya bukan MVP yang disahkan |
| D13 | DEFAULT | PostgreSQL 17 dan Redis 7.4 official image tags hanya infra lokal; patch/digest dikunci M0 sebelum digunakan sungguhan |
| D14 | DEFAULT | Baseline actual setelah opening_at, partial occurrence allocations; legacy import belum ada, penanganan ambiguity meminta klarifikasi |
| D15 | CONFIRMED (historis) | Target delivery 31 Oct 2026 sudah berlalu; bukan deadline aktif atau bukti completion. Android first, satu backend dan satu Flutter developer; studi tujuh hari setelah accepted delivery, iOS terpisah. |
| D16 | DEFAULT | Material 3, Bahasa Indonesia, Beranda/Transaksi/Asisten/Proyeksi; warnings dashboard/list, settings via profile. UX tokens and API extensions are implementation defaults, not findings from the research report |
| D17 | DEFAULT | Python 3.13.7/uv baseline; Flutter 3.44.0/Dart 3.12.0 mengikuti CI/lockfile. Psycopg sync, SQL migrations, constructor injection/StatefulWidget, Material/Geist; JDK21. Runtime pins di repo menjadi rujukan. |
| D18 | DEFAULT | Local PostgreSQL host port 15432 (5432 bind refused by Windows); Redis 6379; loopback only. PostgreSQL 17.11/Redis 7.4.11 official images pinned by inspected digest. No volume deletion |

| D19 | CONFIRMED / DEFAULT | Firebase verifies Google ID token dan revocation, project+UID ownership. User approved all verified Google accounts untuk UAT 2 Nov via FIREBASE_ALLOWED_UIDS=*; restricted lists didukung, empty bukan public access. Emulator hanya lokal/tests. |
| D20 | DEFAULT | Mobile Google Sign-In 7.2.0 plus documented Firebase REST exchange/refresh. ID token memory-only, refresh token in flutter_secure_storage 10.3.4 (Keystore/Keychain); Android backup off. Serialized session operations, no owner cache. Avoid native Firebase SDK persistence in ordinary preferences and incompatible Kotlin 2.4 metadata; retain M0 Kotlin 2.1/JDK21 |
| D21 | DEFAULT | Ordered SQL migrations via explicit python -m app.migrate: checksums, per-schema advisory transaction lock and rollback. Synchronous Psycopg per-request transaction, no ORM/pool. Public profile schema migrated locally; tests use unique synthetic schemas |
| D22 | DEFAULT (historis) | Isolated cost guard M6 bukan policy runtime aktif; jangan mengaktifkan budget blocking dari dokumen lama. Validasi draft dan durable exact usage accounting tetap berlaku. |


## Keputusan lanjutan yang tetap berlaku
- 17 Nov CONFIRMED: implementasi 13 temuan Android UI (2/3/4/6/8/9/11/12/
  15/18/20/21/22) sesuai handoff pengguna. Text scale OS tetap penuh; Bahasa
  Indonesia, Material 3/Geist dan maroon dipertahankan. Reselect mempertahankan
  subview/draft dan menghormati navigation lock; keyboard Done hanya review/
  kalkulasi, bukan financial confirmation. DEFAULT: helper lokal tanpa dependency
  baru, haptic best effort Android mengikuti platform, error build tanpa
  diagnostics pada release. Asset preload dan text-scale cap tetap deferred.

- 12 Nov CONFIRMED: satu run typography/chat sampai CLI deploy dan signed split
  Android release. DEFAULT: Geist 32 angka utama, 24 page/secondary amount,
  20 AppBar, 18 section, 16 body, 14 labels, 12 metadata; headings/body height
  1.3/1.5. Rincian bulanan/acuan dapat dilipat, risk/completeness tetap terlihat.
- 12 Nov CONFIRMED: ringkasan periode menampilkan tiga angka utama; seluruh kategori
  dan acuan tersedia lewat bagian tertutup yang bisa dibuka. Pertanyaan tanggal
  pembelian singkat, rentang tanggal ditampilkan saat input tidak valid.
- 12 Nov: user memilih perbaikan format backend dan tampilan Flutter. DEFAULT:
  subset Markdown lokal (judul, paragraf, bold/italic, daftar), tanpa dependency
  baru; spacing paragraf 12 dp, bagian 20 dp, item 6 dp dan line-height 1.5.
  Penekanan eksplisit dari template; tidak menebak angka/risiko dari prose lama.
- D23: consent version/content-provider fingerprint berubah → acceptance baru;
  domain routes private tetap terlindungi, logout tetap tersedia. Operational
  purge completion+29 hari adalah default; maksimum retensi terkonfirmasi 30 hari.
- User approved Material/local Geist menggantikan shadcn 4 Nov; desain maroon/white.
  Split ABI release dengan ARM64 sebagai artifact utama.
- RQ2 clarification disimpan per owner/conversation, default expiry 30 menit;
  recompute confirmed snapshot pada jawaban, tanpa mengubah ledger/baseline.
- Penjelasan 5 Nov memakai minimum computed context, model memilih evidence IDs,
  backend memvalidasi/render; outage menggunakan jawaban deterministik.
- User approved structured assistant, monthly transactions, ambient warning dan
  projection/review 11 Nov; seluruh nilai/risk dari matching-revision backend,
  bukan kalkulasi UI. Draft review dan final confirm tetap terpisah.
- Penataan docs 11 Nov: bukti historis di archive, active docs hanya konteks kini.
  Tidak mengubah provider, financial policy, biaya, deployment atau research scope.
