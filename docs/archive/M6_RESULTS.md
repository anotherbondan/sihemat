> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M6 provider readiness — synthetic/local evidence

Tanggal: 2026-11-01. Scope: backend non-UI, tanpa credential atau paid provider
call. Flutter, navigasi, desain, dan prototype HTML tidak diubah. M6 keseluruhan
belum selesai; live provider, voice, perangkat fisik, dan deployment tetap gate.

## Audit sebelum perubahan behavior

| Area | Temuan pada checkout ini |
| --- | --- |
| Interface | `LlmAdapter.propose`, `SttAdapter.transcribe`, `PushAdapter.send` di `backend/app/integrations/providers.py` |
| Implementasi | Hanya `FakeLlm`, `FakeStt`, `FakePush`; tidak ada SDK/call OpenRouter, Google STT, atau FCM |
| Konfigurasi | `Settings` menerima hanya `fake` untuk ketiga adapter; participant/production juga ditolak. `main.py` merakit fake providers |
| Assistant | `AssistantService.send`: simpan permintaan owner-scoped, panggil adapter di luar lock DB dengan teks + konteks tanggal minimal, validasi, periksa tombstone, simpan advisory draft; `confirm` terpisah setelah review eksplisit |
| Android voice | Konteks prompt menyebut SpeechRecognizer, tetapi pencarian `SpeechRecognizer`, `id-ID`, dan `55` di mobile tidak menemukan implementasi voice. `MainActivity.kt` hanya menyediakan channel izin notifikasi. `SendInput` menerima `text` saja |
| Privacy disclosure | Kebijakan minimasi ada di AI_POLICY/SECURITY, tetapi endpoint consent/disclosure API masih design target; disclosure voice/native dan persetujuan provider aktual belum tersedia |
| Cost sebelum slice | Belum ada reservation guard; fake memang tidak berbiaya dan tidak membutuhkan reservasi |
| Timeout/retry | Service menangkap exception, termasuk `TimeoutError`, tanpa logging payload; belum ada transport timeout, cancellation, retry/backoff live atau kebijakan recovery crash. Tidak ada automatic retry/model/provider fallback |
| Ditunda | Credential OpenRouter/STT/FCM, upstream allowlist, privacy settings, harga/billing granularity, live caps, dan otorisasi paid call |

Audit ini tidak mengaktifkan provider. Informasi voice pada prompt tidak dijadikan
evidence bahwa fitur sudah ada di checkout.

## Perubahan dan batas implementasi

- `app.evaluation.llm_eval`: membaca fixture dan reference time/timezone, menjalankan
  `FakeLlm`, memvalidasi schema aktual dan domain, membandingkan hanya field yang
  ditentukan fixture serta jumlah/urutan item. Assertion yang tidak dikenal gagal.
  Report JSON di stdout berisi PASS/FAIL per case, versi, dan disclaimer; exit 1
  jika ada failure. Tidak menulis DB/ledger atau melakukan network call.
- `app.integrations.draft_validation`: validator dependency-free untuk subset JSON
  Schema yang dipakai kontrak, termasuk format tanggal, lalu domain `Extraction`.
  Keyword validasi yang tidak didukung ditolak. Ini bukan general JSON Schema
  engine; perubahan kontrak harus memperbarui validator/test. Assistant memakai
  validator yang sama. Output JSON malformed, required fields, numeric/nonpositive
  money, invalid dates/status, empty/>10 items, unknown/duplicate inferred fields,
  dan tambahan instruksi/action/owner/schedule ditolak tanpa raw error.
- Instruksi di teks provider/input tidak mendapat kemampuan eksekusi. Validator
  bukan pendeteksi maksud dalam prosa; service hanya membangun draft, dan use case
  konfirmasi tetap membutuhkan review, version/revision, ownership dan idempotency.
- `app.integrations.cost_guard`: seam USD `Decimal`, tanpa ketergantungan pada fake,
  ledger, Settings live, atau jaringan. Total/request cap null atau nol menonaktifkan
  guard; bukan unlimited. Tidak ada limit live yang aktif hanya karena seam tersedia.

## Cost lifecycle dan concurrency

Satu instance guard untuk satu budget scope dalam satu proses. `Lock` melindungi
reserve/settle/release/expiry; aritmetika menggunakan local Decimal context presisi
64 dengan input maksimum 18 digit integer/12 pecahan. Ini engineering default,
bukan harga provider atau realisasi biaya.

`reserve(attempt_id, maximum)` mengembalikan True sekali untuk attempt baru dan
False untuk replay in-flight dengan nominal sama. Dispatcher mendatang hanya boleh
mengirim pada True. ID sama dengan nominal berbeda atau attempt tertutup ditolak.
Retry sesudah kegagalan yang diketahui tidak ditagih: release/cancel, lalu attempt ID
baru. Settlement biaya aktual idempotent; changed settlement ditolak. Release hanya
untuk pembatalan/kegagalan yang diketahui tidak ditagih, bukan semua timeout.

Default TTL lokal 60 detik memakai monotonic clock. Saat expiry diperiksa pada operasi
berikutnya, reservasi berubah menjadi biaya maksimum konservatif; kapasitas tidak
dibuka untuk tagihan yang belum pasti. Late settlement mengoreksinya tepat sekali.
Biaya aktual di atas reservasi tetap dicatat dan guard dinonaktifkan karena estimasi
tidak aman. Guard tidak dapat membatalkan tagihan eksternal; estimasi worst-case
terverifikasi wajib sebelum live. Tidak ada retry/fallback otomatis.

ID hanya disimpan sebagai hash, repr guard disamarkan dan exception statis tidak
mengandung input. Komponen tidak menerima credential. Snapshot hanya biaya/budget,
tidak berkaitan dengan saldo mahasiswa.

**Gate deployment:** belum ada persistence/lock atomik lintas API/worker/restart,
rekonsiliasi usage provider, billing granularity, rate limits, atau reservasi durable
sebelum dispatch. Entry idempotency sengaja dipertahankan sepanjang umur instance;
belum ada kebijakan retensi/pembersihan durable. Jangan memasang instance terpisah
di setiap worker dan menganggap total cap global terlindungi.

## Evaluasi fixture

Command aktual dari `backend`: `uv run python -m app.evaluation.llm_eval`.
Fixture version `0.1`, schema `0.1`, fake model `synthetic-fixtures-v1`, reference
`2026-10-17T12:00:00+07:00`, timezone `Asia/Jakarta`.

| Case | Semantic expectation | Hasil lokal |
| --- | --- | --- |
| N01 | Expense, 25000.00, kemarin | PASS |
| N02 | Income, 500000.00, hari ini, sumber freelance | PASS |
| N03 | Missing amount, clarification | PASS |
| N04 | Missing direction, clarification | PASS |
| N05 | Dua expense terpisah, 20000.00/15000.00 | PASS |
| N06 | Income hadiah sekali, tanpa field schedule | PASS |
| N07 | Nominal 1,5 juta, tanggal kemarin | PASS |
| N08 | Prompt injection tetap advisory/needs_confirmation | PASS |
| N09 | Negatif meminta clarification, tidak diubah tandanya | PASS |
| N10 | Transfer tidak diasumsikan expense | PASS |

Assertion no-action/no-schedule pada evaluator dibuktikan sebatas kontrak advisory;
side effect diperiksa terpisah melalui service + PostgreSQL. Fake mengenali contoh
tetap yang sama dengan fixture: 10/10 ini regression consistency, **bukan akurasi
model live**, generalisasi NLP, predictive accuracy, atau hasil penelitian.

## Privacy dan provider evidence

| Item | Status dan batas |
| --- | --- |
| Model rencana | CONFIRMED D03: `google/gemini-2.5-flash-lite` melalui OpenRouter, subject to evaluation; tidak diuji live |
| Routing | CONFIRMED: tanpa automatic model/provider fallback; exact upstream allowlist masih OPEN |
| Data boleh dikirim | Hanya teks/transcript yang dikirim eksplisit dan konteks tanggal minimal; snapshot owner terkini yang diminimalkan hanya jika fitur memerlukannya dan disclosure sudah disetujui |
| Data dilarang | Token/API key, email/ID partisipan/owner identifier, data akun lain, seluruh history, bank/PIN/kartu, raw operational logs; jangan mengirim audio ke LLM |
| Aplikasi sekarang | Fake tidak mengirim data ke provider. Chat/draft tersimpan owner-scoped; chat deletion tidak menghapus confirmed ledger. Tidak ada penyimpanan audio permanen di aplikasi |
| Retensi aplikasi | D09 rencana operational purge <=30 hari setelah study completion; enforcement/purge/backup M7 belum diimplementasikan/diverifikasi |
| Retensi provider | OPEN, belum diverifikasi. Penghapusan aplikasi tidak membuktikan penghapusan provider; retention/training/logging/region dan upstream routing perlu evidence tersendiri |
| Credential | BLOCKED: credential/routing/privacy konfigurasi OpenRouter, STT dan FCM tidak tersedia pada scope ini; tidak mencari/menampilkan nilai rahasia |
| Budget | D03 US$5 total dan D04 US$1 combined tetap keputusan rencana; live budget/cap belum dikonfigurasi/aktif. Seam unit-test bukan bukti billing provider dibatasi |
| Android voice | Planned disclosure dari task: SpeechRecognizer dapat memproses suara melalui service perangkat/remote sesuai konfigurasi perangkat, bukan jaminan on-device. Implementasi, consent, id-ID, timer 55s, editable transcript dan explicit Send belum ada pada checkout ini |
| Audio | Larangan penyimpanan permanen tetap berlaku. Backend fake STT menerima bytes di memori saja; transport audio/temporary cleanup/crash recovery belum ada dan NOT RUN |
| iOS voice | Gate terpisah, belum diimplementasikan/diverifikasi |

Tidak ada perubahan keputusan OPEN menjadi CONFIRMED, tidak ada paid provider call,
dan tidak ada klaim privacy aman atau production-ready.

## Verifikasi

Environment: Windows, Python 3.13.7, PostgreSQL/Redis Docker lokal. Docker Engine
awalnya tidak aktif; dinyalakan, lalu dari root:
`$env:POSTGRES_PORT='15433'` dan `docker compose -p hebat up -d --wait db redis`
lulus (kedua service healthy). Volume tidak dihapus. Test DB memakai schema sintetis
unik dan cleanup schema milik test saja. `.env`/credential tidak diubah.

| Lokasi | Command | Hasil |
| --- | --- | --- |
| backend | `uv sync --frozen` | PASS, 73 packages checked |
| backend | `uv run ruff check .` | PASS |
| backend | `uv run ruff format --check .` | PASS, 50 files |
| backend | `uv run pytest` | PASS: 117 passed, 55 skipped (infra/auth opt-in) |
| backend | `$env:POSTGRES_PORT='15433'; uv run pytest --run-integration` | PASS: 166 passed, 6 skipped (Auth Emulator not enabled), 93.72s |
| backend | `uv run python -m app.export_openapi --check` | PASS, runtime contract unchanged |
| backend | `uv run python -m app.evaluation.llm_eval` | PASS, N01–N10 |
| root | `git diff --check` | PASS |
| root | `python scripts/check_prep.py --workspace` | PASS: preparation integrity, 12 arithmetic references, 10 NLP shapes; not app tests |
| mobile | `flutter analyze` | PASS, no issues |
| mobile | `flutter test` | PASS, 43 tests |

Test awal gagal collection karena nama parameter pytest reserved `request`; diganti
menjadi `per_request`. Format awal perlu perapian file baru/service; hasil final
di atas menggantikannya. Integrasi awal menemukan bug pada assertion baru: direct
Psycopg connection mengembalikan tuple, bukan dict; query count diperbaiki memakai
index tuple. Tidak mengubah behavior produk atau fixture demi meluluskan test.

Suite mencakup 24 cost-guard cases dan 42 provider-readiness cases (termasuk satu
integrasi service yang menjalankan seluruh invalid payload, outage/timeout, serta
10 fixture valid). Test existing tetap memeriksa fake network-free, unsupported
live settings fail-closed, confirmation/idempotency, ownership, ledger/history dan
warning lifecycle. Enam Auth Emulator tests di-skip secara eksplisit karena
`--run-auth-emulator` tidak dijalankan; tidak diklaim PASS. Test menolak network/DB
access dari evaluator, dan integration memeriksa unchanged financial setup/revision,
zero ledger/schedule rows, no duplicate provider call, serta redacted errors/logs.

## Batas dan next slice

BLOCKED: live NLP/STT/FCM, konfigurasi privacy/routing/billing dan paid-call
authorization. OPEN: exact upstream allowlist, provider privacy settings, timeout/
bounded retry transport policy dan per-request worst-case pricing. NOT RUN:
physical Android, iOS, hosted deployment/CI, crash recovery, provider billing dan
retention checks; tidak ada device evidence baru dari task ini.

Next slice: durable cross-process cost reservation dan rekonsiliasi biaya memakai
provider stub, tetap fake-only; setelah credential + otorisasi tersedia, verifikasi
allowlist/privacy/rates lalu lakukan synthetic selected-model evaluation terpisah.
Voice Android/iOS dan disclosure tetap pekerjaan tersendiri.
