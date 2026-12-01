> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Pemeriksaan fungsional RQ2 — 4 November 2026

## A. Executive Summary

Pemeriksaan mengikuti [SKENARIO_CHECK.md](../SKENARIO_CHECK.md), FT-01–FT-08, terhadap repository lokal terbaru. Hasil keseluruhan: **0 PASS, 8 PARTIAL, 0 FAIL, 0 NOT IMPLEMENTED, 0 BLOCKED**. Status PARTIAL berarti ada bukti perilaku lokal, tetapi belum seluruh kriteria wajib terverifikasi; kriteria database, provider live, APK/perangkat, dan OS yang tidak dijalankan diberi **BLOCKED** secara eksplisit di bawah. Angka ini bukan tingkat keberhasilan partisipan.

**Kesiapan: NOT READY untuk pelaksanaan penuh delapan skenario dengan partisipan.** Perhitungan deterministik dan alur review/konfirmasi memiliki bukti lokal yang baik. Namun bukti terbaru belum menghubungkan Flutter → backend terpasang → PostgreSQL → dashboard, belum menguji ekstraksi input asli dengan provider live pada versi yang sesuai, dan belum membuktikan izin ditolak/dicabut pada OS. Rehearsal lokal dengan data sintetis dapat dilakukan sambil menutup gate tersebut.

Temuan terkonfirmasi: analyzer gagal pada dua pemanggilan `HebatShadcn` di alat capture UI yang tertinggal setelah migrasi Material. Fixture pagination percakapan juga menganggap `latest_only=true` sebagai halaman lanjutan, sehingga test yang lulus tidak benar-benar membuktikan fallback lintas halaman backend lama. Tidak ditemukan bukti baru pelanggaran keamanan ledger; ini bukan jaminan ketiadaan bug karena pengujian database tidak dijalankan.

### Baseline dan batas pemeriksaan

- Waktu pemeriksaan: 4 November 2026, sekitar 19:20–19:40 WIB; Windows 11, PowerShell, workspace `C:\Users\anand\CSUI\PROJECTS\HEBAT`.
- HEAD: `6935fe59f12aa513cc141669d297eee3b76cfbf5` (`feat: lightweight release`). Working tree dan index awal bersih. Rencana menyebut perubahan staged setelah `2d550ab`; pada kondisi aktual perubahan tersebut telah dikomit di `6935fe5`. `git diff --stat 2d550ab HEAD`: 29 file, 1.429 penambahan, 640 penghapusan. Tidak ada staged diff untuk diuji secara terpisah.
- Python 3.13.7 dari `backend/.venv`; Flutter 3.44.0, framework `559ffa3f75`, Dart 3.12.0. Versi ini diperiksa langsung, bukan disalin dari laporan lama.
- Tidak mengubah source, dependency, staging, konfigurasi, atau deployment. Satu-satunya file laporan yang dibuat adalah dokumen ini. Test dapat menghasilkan cache/build sementara yang diabaikan Git.
- Tidak menjalankan migrasi, integration/auth-emulator test, penghapusan schema, akses data keuangan produksi, provider berbayar, instalasi APK, atau deployment. Fixture `account_database` melakukan `migrate()` dan `DROP SCHEMA ... CASCADE`; sengaja tidak dipakai.

### Arsitektur dan otoritas data yang diperiksa

Flutter Material/Geist memakai repository HTTP dan Firebase session, dengan `SessionLedgerRepository` memeriksa akun sebelum dan sesudah request. FastAPI membentuk identity dari autentikasi. Service ledger, planning, assistant, warning, dan notification berbagi backend modular; PostgreSQL menyimpan data/receipt, Celery/Redis menangani pekerjaan push. Keberadaan modul bukan bukti service terpasang telah memakai versi ini.

Saldo dihitung di `backend/app/services/ledger.py`: saldo awal ditambah net transaksi confirmed setelah anchor hingga `as_of`. Nominal domain memakai Decimal/string dua desimal; timezone profil menentukan tanggal/periode. `planning_domain.py` memakai jadwal confirmed, mengurangi alokasi realisasi eksplisit, dan menjaga baseline/skenario terpisah. Riwayat pemasukan tidak otomatis dianggap akan berulang. Cakupan kurang menghasilkan `needs_review`, bukan klaim aman.

Pertanyaan FT-02–FT-06 melewati **router dan template deterministik** `assistant_queries.py`, bukan LLM. Jalur FT-01 menghasilkan draft advisory melalui adapter; hanya endpoint confirm yang mengubah ledger. Runtime menyediakan fake serta OpenRouter dengan konfigurasi eksplisit; test provider menggunakan transport tiruan. Keberhasilan fake/transport tiruan tidak membuktikan kemampuan atau ketersediaan provider live.

### Register bukti baru dan command

| ID | CWD / command atau operasi | Expected | Actual / hasil |
|---|---|---|---|
| E01 | Root: `git status --porcelain=v1`, `git rev-parse HEAD`, `git log -3 --oneline`, `git diff --cached --stat`, `git diff --stat 2d550ab HEAD` | Baseline jelas; kerja sebelumnya terjaga | Bersih sebelum laporan; HEAD/diff di atas; staged kosong |
| E02 | Backend: `.\.venv\Scripts\python.exe -m pytest -q -m "not integration and not auth_emulator"` | Suite tanpa DB/emulator/live | **236 passed, 74 deselected in 6.41s**, exit 0 |
| E03 | Backend: `.\.venv\Scripts\python.exe -m app.export_openapi --check` | Schema runtime sama dengan contract committed | **PASS: runtime OpenAPI matches versioned contract**, exit 0; modul memaksa test/disabled/fake dan tidak menulis schema pada `--check` |
| E04 | Mobile: `flutter test --no-pub --reporter compact` | Widget/unit regression lulus | **127 tests, All tests passed**, sekitar 24 detik, exit 0 |
| E05 | Mobile: `flutter analyze --no-pub` | Tidak ada error | **FAIL**, exit 1; 2 `undefined_function`, `tool/capture_ui_preview.dart:181:15` dan `:195:15`: `HebatShadcn` tidak didefinisikan; 41,5 detik |
| E06 | Backend: PowerShell here-string Python melalui `@' ... '@ \| .\.venv\Scripts\python.exe -`; probe input asli FT-01–FT-06, lalu input lengkap FT-05/06 | Routing/angka/klarifikasi sesuai aturan, tanpa mutasi | Hasil terperinci pada C; semua assertion deep-copy di helper `query()` lulus; exit 0 |
| E07 | Backend: Python in-memory melalui command stdin yang sama; subclass `AssistantService` mengganti `run` dan koneksi dengan stub | 0/1 row, marker, parameter owner, cursor ditolak | Tiga probe lulus: kosong, satu, cursor; exit 0. Tidak mengeksekusi SQL/PostgreSQL |
| E08 | Root: `Get-Item -LiteralPath build/releases/hebat-release.apk`; `Get-FileHash -LiteralPath build/releases/hebat-release.apk -Algorithm SHA256`; ZIP dibuka read-only dengan `System.IO.Compression.ZipFile::OpenRead` | Identitas/ABI artifact sesuai laporan release | 21.124.478 byte; SHA-256 `99eb6d83e3b05d6d4a28b79a529e79788dfcd6629b9757d2633260f00fbb780f`; native ABI hanya `arm64-v8a`; 0 entry shadcn/country_flags |
| E09 | Backend: `platform.python_version()`, `platform.platform()`; mobile: `flutter --version`; root: `Get-Date -Format o` | Environment dapat ditelusuri | Python/Windows/Flutter/Dart sebagaimana dicatat di atas |
| E10 | Backend: probe Python stdin in-memory `answer()` dengan expense multi-kategori, income dan data kosong; command invocation sama dengan E06 | Total/ranking/null category/empty benar; input tak berubah | PASS semua assertion, exit 0; dataset dan actual pada D |

Percobaan awal Python dalam sandbox gagal `Access is denied` pada executable Python313, termasuk percobaan `--version`; E02/E03/probe berhasil setelah eksekusi dengan eskalasi. Percobaan Flutter test dalam sandbox tertahan tanpa output dan dihentikan dengan Ctrl-C (exit 1); E04 dijalankan ulang dengan eskalasi. Analyzer juga dijalankan dengan eskalasi untuk akses SDK/cache. Kegagalan environment awal tersebut tidak dihitung sebagai kegagalan fungsi aplikasi. Tidak menjalankan `pub get` atau menambah dependency untuk mengatasi environment.

**Bukti historis, bukan rerun:** [CHAT_QUERIES_RESULTS_2026-11-04.md](CHAT_QUERIES_RESULTS_2026-11-04.md) mencatat 31 query tests termasuk dua PostgreSQL test dan 127 Flutter tests sebelum lightweight release. [LIGHTWEIGHT_RELEASE_2026-11-04.md](LIGHTWEIGHT_RELEASE_2026-11-04.md) mencatat split build tanpa test/analyzer/UAT dan tanpa deployment. [OPENROUTER_DIAGNOSIS_2026-11-03.md](OPENROUTER_DIAGNOSIS_2026-11-03.md) mencatat draft live pada versi sebelumnya; tidak menggantikan penerimaan versi terbaru.

## B. Functional Test Matrix

| ID | Skenario | Status | Temuan utama | Prioritas tindak lanjut |
|---|---|---|---|---|
| FT-01 | Pencatatan bahasa alami | PARTIAL | Review/confirm/retry widget lulus; fake tidak memahami kalimat asli; NLP live, persistensi dan duplikasi PostgreSQL terbaru BLOCKED | P1 |
| FT-02 | Ringkasan keuangan | PARTIAL | Input asli menghasilkan angka backend sesuai fixture; konsistensi DB/dashboard terpasang BLOCKED | P1 |
| FT-03 | Pola pengeluaran | PARTIAL | Kategori diranking dari ledger deterministik; bukan penemuan pola oleh LLM; data multiakun DB terbaru BLOCKED | P1 |
| FT-04 | Proyeksi | PARTIAL | Akhir bulan/bulan depan, risiko dan keterbatasan data lulus di domain; alur perangkat terpasang BLOCKED | P1 |
| FT-05 | Dampak pembelian | PARTIAL | Input asli meminta tanggal; input lengkap memberi delta −Rp500.000; nonmutasi DB terbaru BLOCKED | P1 |
| FT-06 | Pengurangan bulanan | PARTIAL | Input asli meminta jadwal; input lengkap memberi delta +Rp600.000 selama tiga occurrence; DB/UAT BLOCKED | P1 |
| FT-07 | Notifikasi ditolak | PARTIAL | Fake permission dan warning UI lulus; transaksi/proyeksi end-to-end ketika OS denied BLOCKED | P1 |
| FT-08 | Notifikasi dicabut | PARTIAL | Unit sync permitted→denied menghasilkan revoked tanpa token; OS suppression dan rangkaian resume nyata BLOCKED | P1 |

Tidak ada skenario diberi PASS hanya dari inspeksi source. Kegagalan analyzer adalah kegagalan pemeriksaan statis terkonfirmasi, bukan alasan mengklaim seluruh skenario FT gagal. Temuan fake FT-01 dibatasi pada adapter fixture, bukan vonis terhadap provider live.

## C. Detailed Findings

### Data dan cara mereproduksi probe lokal

E06 memakai `backend/tests/test_assistant_queries.py::query` dan `test_planning.py::pure_basis`, tanpa database: timezone Asia/Jakarta, `NOW=2026-01-10T05:00:00Z` (12.00 WIB), revision 7, saldo awal Rp2.000.000 pada 1 Januari 00.00 UTC, batas aman Rp1.000.000. Satu expense Rp100.000 pada 2 Januari, kategori Makan. Jadwal `synthetic rent` Rp600.000 setiap bulan mulai 31 Januari; Januari telah dialokasikan Rp100.000 sehingga sisa Rp500.000. Coverage income/expense sampai 31 Desember 2027. Saldo tercatat Rp1.900.000. Setiap `query()` membuat fixture baru dan membandingkan deep-copy seluruh input setelah jawaban; skenario independen dan tidak mengubah ledger/jadwal fixture.

Untuk E06, source stdin yang dieksekusi berikut dapat dijalankan kembali dari backend dengan PowerShell here-string yang dipipe ke `.\.venv\Scripts\python.exe -`:

```python
import sys, re, json
from pathlib import Path
sys.path.insert(0, 'tests')
from test_assistant_queries import query, NOW
from app.services.assistant_queries import route
from app.integrations.providers import FakeLlm
text = Path('../docs/SKENARIO_CHECK.md').read_text(encoding='utf-8')
for n in range(1, 7):
    section = text.split('## FT-%02d' % n)[1].split('## FT-')[0]
    original = re.search(r'^> (.+)$', section, re.M).group(1)
    kind = route(original)
    result = (FakeLlm().propose(original, {
        'reference_on': '2026-01-10', 'yesterday_on': '2026-01-09'
    }) if n == 1 else query(kind, original)[0])
    print(json.dumps(dict(scenario=n, input=original, route=kind,
                          actual=result), ensure_ascii=True))
for kind, text in [
    ('purchase', 'Kalau saya membeli Rp500.000 besok, bagaimana sampai akhir bulan depan?'),
    ('reduction', 'Kalau saya mengurangi Rp200.000 setiap bulan selama 3 bulan untuk synthetic rent?')
]:
    print(json.dumps(dict(input=text, actual=query(kind, text)[0]), ensure_ascii=True))
```

Dataset test lain berada di `contracts/examples/ledger-v0.1.json`, `planning-v0.1.json`, `assistant-v0.1.json`, dan fake repository pada `mobile/test/`. Suite mencakup tanggal lintas timezone, saldo negatif, missing data, stale revision dan kegagalan provider dengan transport tiruan. Fixture bukan data pengguna dan tidak membuktikan kondisi deployment.

Label kriteria di bawah mengikuti urutan checklist masing-masing FT dalam panduan. **PASS lokal** membatasi klaim pada domain/widget/probe yang disebut; **BLOCKED** berarti bukti wajib lintas layer atau OS belum diperoleh.

### FT-01 — Pencatatan transaksi bahasa alami

**Status: PARTIAL.**

Implementasi: `mobile/lib/features/assistant/assistant_screen.dart` (Send, koreksi, review, confirm); `backend/app/services/assistant.py::send/edit/confirm`, `assistant_models.py`; `integrations/draft_validation.py`, `fake_drafts.py`; `services/ledger.py`. Alur: Send eksplisit → draft tervalidasi → PATCH review → POST `/transaction-drafts/{id}/confirm` → ledger/receipt/revision dalam transaksi service.

E06 menjalankan kalimat asli: “Saya baru saja menerima Rp500.000 dari pekerjaan freelance hari ini. Tolong catat sebagai pemasukan.” Route = `transaction`; FakeLlm mengembalikan `needs_clarification`, kind/amount/occurred_on/income_source semuanya null. Expected untuk adapter ekstraksi umum adalah income 500000.00, freelance, tanggal lokal hari ini. Actual fake sesuai keterbatasan lookup exact fixture; bukan pengujian provider live. Input fixture berbeda, “hari ini terima 500 ribu dari freelance.”, diperiksa suite `test_fixed_fake_examples_and_contract_domain_consistency` dan evaluator fake; tidak boleh menggantikan input asli tanpa catatan.

E04 lulus pada `correction is advisory; separate visible confirm writes transaction`, `unknown confirm retries exact operation and blocks double tap`, `stale review requires reload; provider outage leaves manual entry`, ambiguous fields, serta late response/account switch. E02 memverifikasi validasi schema/domain fixture, bukan commit DB. Inspeksi confirm memeriksa review, expiry, draft version, financial revision, confirmed link dan receipt sebelum financial command. Pengujian atomicity/concurrency/owner di `test_assistant.py` bertanda integration dan tidak dijalankan.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1–5: maksud, income, Rp500.000, sumber, tanggal | BLOCKED untuk NLP live/input asli. Fake asli menghasilkan null; fixture fixed mendapat bukti lokal E02 |
| 6: konfirmasi | PASS lokal E04, tidak ada write sebelum Send/review/confirm pada fake repository |
| 7–9: tersimpan DB, riwayat owner, saldo/ringkasan baru | BLOCKED: belum ada uji database terbaru/alur perangkat tersambung |
| 10: tanpa duplikasi | PASS lokal untuk reuse operation key/double tap E04; BLOCKED untuk duplicate commit PostgreSQL |

Masalah/dampak: rehearsal menggunakan fake tidak dapat mengukur NLP kalimat asli, walaupun form manual dapat melengkapinya. Rekomendasi **P1**: uji kalimat asli dan variasi dengan provider live yang disetujui, lalu konfirmasi pada akun sintetis DB terisolasi; verifikasi satu ledger row setelah retry dan saldo +Rp500.000. Jangan memperluas fake lalu menganggapnya akurasi live.

### FT-02 — Ringkasan kondisi keuangan

**Status: PARTIAL.**

Implementasi: `assistant_queries.py::route/answer`, `ledger.py::reconcile` dan owner-scoped service reads; Flutter menampilkan content persisted dan peringatan historical revision. Input asli “Bagaimana kondisi keuangan saya bulan ini?” menghasilkan route `summary` tanpa LLM.

E06 actual: periode 1–10 Januari 2026, income Rp0, expense Rp100.000, saldo Rp1.900.000, label data parsial sejak saldo awal, acuan WIB. Expected saldo = 2.000.000 − 100.000; cocok. Saldo tercatat mencakup anchor/net aktual dan bukan sekadar net bulan. E02 `test_month_timezone_reconciliation_and_negative_balance`, `test_selected_period_opening_and_closing_differ_from_current_balance` dan fixture shared lulus. E04 query Send/historical answer, exact negative balance, refresh child, account switch lulus.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1: akses data keuangan pengguna | PASS lokal fungsi menerima fixture; BLOCKED akses DB akun terbaru |
| 2–5: periode, income, expense, saldo | PASS lokal E02/E06; timezone eksplisit, Decimal |
| 6–8: konsistensi DB, dashboard, transaksi baru | BLOCKED lintas backend/DB/mobile; unit/widget masing-masing lulus, bukan bukti end-to-end |
| 9: tanpa transaksi | PASS lokal reconciliation fixture/suite; lihat probe tambahan D untuk respons kosong; BLOCKED layar akun kosong nyata |

Tidak ditemukan salah hitung pada fixture yang dijalankan. Rekomendasi **P1**: rekam satu pemasukan confirmed pada dataset sintetis yang memiliki beberapa bulan transaksi, bandingkan query, dashboard dan SQL owner/period pada revision baru. Jangan memperlakukan jawaban backend sebagai bukti kemampuan generatif AI.

### FT-03 — Analisis pola pengeluaran

**Status: PARTIAL.**

Implementasi: `ledger.py::reconcile` mengelompokkan kategori confirmed, `assistant_queries.py::answer` mengurutkan expense positif (hingga lima terbesar), menampilkan “Tanpa kategori” dan label seri. Kategori berasal dari metadata transaksi yang telah dikonfirmasi; query tidak mengarang klasifikasi atau menemukan tren longitudinal.

E06 input asli “Bulan ini saya paling banyak mengeluarkan uang untuk apa?” → `categories`; actual Makan Rp100.000, label data parsial dan acuan WIB. Sesuai satu expense dalam fixture. E02 query category dan ledger category/timezone tests lulus. Dataset multi-kategori/empty tambahan diperiksa pada D.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1: pengambilan expense | PASS lokal fixture; BLOCKED query owner DB terbaru |
| 2–4: kelompok, total, terbesar | PASS lokal E02/E06 dan probe tambahan D; kategori null diberi label |
| 5: insight data aktual | PASS lokal terhadap data fixture; BLOCKED konsistensi ledger tersimpan/live |
| 6: income tidak menjadi expense | PASS lokal reconciliation dan probe campuran D |
| 7: kosong | PASS lokal probe D; tidak mengarang kategori |

Tidak ditemukan kategori fiktif pada jawaban yang diuji. Rekomendasi **P1**: verifikasi ranking pada DB dua owner, beberapa kategori, uncategorized, tie dan tanpa expense. **P2**: jelaskan dalam protokol bahwa fitur ini ranking kategori confirmed, bukan analisis pola bebas oleh model.

### FT-04 — Proyeksi kondisi keuangan

**Status: PARTIAL.**

Implementasi: `assistant_queries.py::answer/projection_text`, `planning.py`, `planning_domain.py::forecast/expand`; Flutter `planning_screen.dart`, `projection_chart.dart`, `projection_details.dart`. Snapshot memakai satu `as_of`, revision, timezone dan jadwal confirmed. Actual expense yang dialokasikan mengurangi sisa rencana sehingga tidak dihitung dua kali. Tidak mempelajari recurrence dari histori secara otomatis.

E06 kalimat asli → `projection`: 31 Januari Rp1.400.000, 28 Februari Rp800.000; minimum Rp800.000 pada 28 Februari, pertama di bawah safe Rp1.000.000 pada 28 Februari. Expected: Rp1.900.000 − sisa Januari Rp500.000 − Februari Rp600.000. Actual cocok. Penjelasan menyebut conditional confirmed schedule/net harian, bukan jaminan intraday. E02 menguji month-end Jakarta, clamp kalender/leap, coverage kurang/threshold null dan partial allocations. E04 projection stale/failed refresh menghapus hasil lama, conditional details dan small-screen/large-text lulus.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1–5: data relevan, akhir bulan, bulan depan, metode, status risiko | PASS lokal E02/E06; BLOCKED provenance DB terbaru pada perangkat |
| 6: penjelasan hasil | PASS lokal template backend E06; tidak memanggil LLM |
| 7: aktual vs estimasi | PASS lokal label/snapshot UI E04 dan respons E06 |
| 8: keterbatasan histori | PASS lokal missing coverage menghasilkan needs_review; BLOCKED pemahaman partisipan |

Tidak ada perbedaan arithmetic fixture. Rekomendasi **P1**: uji backend terpasang dengan opening/coverage/jadwal tersimpan, termasuk yang belum lengkap. **P2**: jelaskan bahwa kecukupan bersyarat pada jadwal yang diketahui; histori tidak otomatis meramalkan pemasukan tidak tetap.

### FT-05 — Dampak pembelian Rp500.000

**Status: PARTIAL.**

Implementasi: router purchase, `amount_in/purchase_date`, `SimulationInput` dan `forecast`. Input asli dijalankan lebih dulu; tidak memiliki tanggal pembelian. Actual meminta “Kapan rencana pembeliannya?” dan kirim ulang pertanyaan lengkap dengan tanggal besok/ISO. Ini guard finansial yang sesuai, bukan transaksi gagal atau ledger write.

Setelah itu E06 memakai “Kalau saya membeli Rp500.000 besok, bagaimana sampai akhir bulan depan?” Actual pembelian 11 Januari; baseline akhir Februari Rp800.000, skenario Rp300.000, delta −Rp500.000; akhir Januari Rp900.000, first breach 31 Januari. Ledger fixture dan jadwal tetap identik. E02 menguji exact IDR, ambiguity/date invalid dan immutability. E04 form simulasi mengirim `purchase_amount: '500000.00'` dan membuang hasil saat stale.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1–2: hipotetis, nominal | PASS lokal router/parser E02/E06; input asli klarifikasi tanggal |
| 3–6: perubahan, dua akhir bulan, risiko | PASS lokal setelah input lengkap E06 |
| 7: data aktual tak berubah | PASS lokal deep-copy E06; BLOCKED perbandingan tabel DB/revision/outbox terbaru |
| 8: tidak menjadi transaksi | PASS lokal route purchase tanpa draft; BLOCKED end-to-end persistence perangkat |

Rancangan tidak menerima follow-up tanggal pendek dengan memori konteks; harus mengirim ulang pertanyaan lengkap. Dampak UAT: satu langkah klarifikasi tambahan. Rekomendasi **P1**: jalankan input asli tanpa bantuan lebih dulu dan catat klarifikasi, kemudian uji input lengkap/nonmutasi DB. **P2**: pastikan instruksi pengulangan mudah dipahami; tanggal hari ini tidak didukung untuk skenario purchase yang mensyaratkan tanggal future.

### FT-06 — Pengurangan Rp200.000 per bulan selama tiga bulan

**Status: PARTIAL.**

Implementasi: `assistant_queries.py` memilih tepat satu active monthly expense source, `planning_domain.py` mengurangi setiap occurrence terpilih; tidak mengurangi pendapatan, semua kategori, atau actual yang sudah dialokasikan.

E06 input asli → `reduction`, horizon “tiga bulan” dikenali; actual menanyakan jadwal bulanan mana, menyebut `synthetic rent`, dan meminta pertanyaan lengkap. Sesudah itu input “Kalau saya mengurangi Rp200.000 setiap bulan selama 3 bulan untuk synthetic rent?” menghasilkan horizon sampai 10 April 2026. Baseline Rp200.000, skenario Rp800.000, delta +Rp600.000. Tiga occurrence 31 Januari/28 Februari/31 Maret masing-masing berkurang Rp200.000; bukan tiga bulan selalu 90 hari. Saldo skenario akhir Januari Rp1.600.000, Februari Rp1.200.000, minimum Rp800.000 pada 31 Maret; masih berisiko terhadap batas Rp1.000.000. Fixture tidak berubah. E02 menolak reduction berlebih Rp900.000 dan horizon tidak didukung.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1: instruksi pengurangan | PASS lokal routing/clarification; tidak memilih jadwal diam-diam |
| 2–5: bulanan, tiga bulan, baseline, kumulatif | PASS lokal E02/E06; delta +600000.00 |
| 6: dapat dipahami pengguna | BLOCKED usability manusia; respons numerik/label tersedia secara lokal |
| 7: aktual tak berubah | PASS lokal deep-copy; BLOCKED DB terbaru |
| 8: asumsi dijelaskan | PASS lokal source/nominal/per-occurrence/horizon E06; BLOCKED pemahaman partisipan |

Rencana tiga bulan memerlukan jadwal confirmed yang bisa dipilih dan coverage mencukupi; nominal tidak boleh membuat sisa pengeluaran negatif. Rekomendasi **P1**: siapkan fixture DB jadwal/realisasi yang valid dan ulangi tanpa mengarahkan peserta sebelum klarifikasi. **P2**: uji source ambigu/multiple source dan frasa lengkap setelah klarifikasi; parser bounded bukan planner dialog umum.

### FT-07 — Notifikasi ditolak

**Status: PARTIAL.**

Implementasi: `push_permission.dart::PushSession`, `warnings_screen.dart`, `ledger_screen.dart`, `dashboard_view.dart`; backend `warnings.py`, `notifications.py`. Perhitungan/persistensi warning dipisahkan dari eligibility outbox. Warning tidak memerlukan LLM.

E04 `denied permission leaves warnings visible; preferences require confirmation and retry same key` lulus dengan gateway/repository fake: warning current-below-safe tetap terlihat dan preferensi perlu confirm. Ledger/dashboard/projection tests lulus terpisah; tidak otomatis menjadi bukti transaksi ketika OS permission denied. Backend `test_push_off_never_blocks_warning_or_ledger_and_no_retroactive_push` adalah integration dan dikecualikan E02.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1: dapat menolak | PASS lokal gateway fake; BLOCKED dialog izin OS |
| 2: aplikasi tetap dipakai | PASS lokal warning page tanpa push E04; BLOCKED rangkaian perangkat |
| 3–5: pencatatan, simpan, dashboard baru | BLOCKED end-to-end pada kondisi OS denied |
| 6: proyeksi dapat diakses | PASS lokal fitur/widget terpisah; BLOCKED gabungan permission denied nyata |
| 7: deteksi risiko | PASS lokal domain arithmetic E02; BLOCKED persisted episode DB terbaru |
| 8: akses risiko in-app | PASS lokal warning UI E04 |
| 9: tidak bergantung izin push | Didukung inspeksi pemisahan service dan fake widget; BLOCKED validasi lintas layer terbaru |

Tidak ada kegagalan widget denied yang teramati. Rekomendasi **P1**: pada Android akun sintetis, tolak prompt OS lalu ulangi FT-01, dashboard, projection dan warning; cocokkan DB dan pastikan tidak memerlukan FCM/LLM untuk akses risiko. Jangan menyebut FakePush sebagai pengiriman OS.

### FT-08 — Notifikasi dicabut

**Status: PARTIAL.**

Implementasi: `app.dart::didChangeAppLifecycleState` sync push saat resume; `auth_gate.dart` menaikkan `_resume`; `LedgerScreen.didUpdateWidget` sync permission; `WarningsScreen.didUpdateWidget` reload ketika resume berubah. `PushSession.sync` menerjemahkan permitted→denied menjadi revoked dan menghilangkan token pada payload. Backend recheck eligibility diperlukan sebelum dispatch.

E04 `resume refresh reports revocation; logout removes token before closing session` lulus: pertama permitted dengan synthetic token, kemudian denied, payload terakhir revoked tanpa token; setelah revoke/closed, sync tidak menambah write. Ini pemanggilan `sync()` langsung dalam unit test, bukan perubahan OS atau bukti callback lifecycle end-to-end. Warning route dari push `/warnings` menerima `resume` dari argumen default 0; refresh otomatis route itu perlu diuji terpisah dari embedded warning page.

| Kriteria wajib | Hasil dan batas bukti |
|---|---|
| 1: tetap berjalan setelah revoke | PASS lokal PushSession; BLOCKED OS/app lifecycle nyata |
| 2: status izin | PASS lokal permitted→denied→revoked E04; BLOCKED pembacaan platform/resume nyata |
| 3–6: transaksi tersimpan, dashboard, proyeksi | BLOCKED rangkaian perangkat setelah pencabutan |
| 7–8: deteksi/akses risiko | PASS lokal domain/warning widget terpisah; BLOCKED persisted warning terbaru sesudah resume |
| 9: push tidak muncul | BLOCKED OS; test fake tidak dapat membuktikan absence delivery |
| 10: tanpa crash/error akibat perubahan izin | PASS lokal unit sync; BLOCKED perangkat/settings/system callback |

Tidak ada crash unit yang teramati. Rekomendasi **P1**: berangkat dari permitted, cabut di Settings, resume aplikasi, periksa state device backend, kemudian ulangi transaksi/proyeksi/warning. Gunakan pengamatan OS dan percobaan dispatch sintetis yang diotorisasi; jangan menyimpulkan tidak ada push hanya dari hilangnya token di fake payload.

## D. Cross-Feature Integration Findings

### Probe tambahan ringkasan dan kategori (E10)

Dengan profil dan NOW yang sama dengan E06, probe mengganti ledger fixture dengan lima row bertanggal `2026-01-02T00:00:00Z`: income Rp500.000 kategori Freelance; expense Makan Rp100.000 dan Rp50.000; expense Transport Rp150.000; expense tanpa kategori Rp25.000. Expected/actual `income=500000.00`, `expense=325000.00`, `recorded_balance=2175000.00`. Respons kategori menampilkan Makan Rp150.000 dan Transport Rp150.000 sebagai nilai seri, lalu Tanpa kategori Rp25.000; tidak menampilkan Freelance sebagai expense. Assertion string kategori, angka DTO dan deep-copy input semuanya lulus.

Pemanggilan `answer('summary', ..., profile, [], NOW)` menghasilkan income/expense `0.00` dan saldo `2000000.00`, bukan saldo nol. `answer('categories', ..., profile, [], NOW)` menghasilkan “Belum ada pengeluaran tercatat.” Seluruh assertion lulus dan input tidak berubah. Ini data sintetis in-memory; tidak ada transaksi disimpan atau akun DB yang dibaca. Untuk mengulang, bentuk rows berupa dict `kind`, Decimal `amount`, `category`, datetime aware `occurred_at`, lalu panggil `answer` sebagaimana E06 dan cocokkan expected di atas.

### Bukti dan celah integrasi inti

| Integrasi | Bukti baru | Yang belum terverifikasi |
|---|---|---|
| AI → database | Validasi advisory/Decimal dan review/confirm/retry widget E02/E04; inspeksi confirm memakai financial command atomik | Ekstraksi provider live input asli; duplicate/concurrent confirm, rollback, dua-owner DB: BLOCKED |
| Transaksi → dashboard → jawaban | Reconciliation deterministik dan stale historical reply E02/E04; aritmetika E06 | Confirm nyata di DB lalu dashboard/query pada revision sama: BLOCKED |
| Analisis → proyeksi | Domain exact money/calendar/allocation E02; projection UI dan error E04 | Satu owner snapshot DB terbaru dengan histori/coverage sebenarnya: BLOCKED |
| Simulasi → proyeksi → risiko | E06 deep-copy tidak berubah; delta/risk/tanggal sesuai fixture | Perbandingan tabel ledger/schedule/profile/receipt/warning/outbox sebelum/sesudah: BLOCKED |
| Risiko → permission | Gateway fake revoked/denied, warning widget dan quiet-hour domain E02/E04; inspeksi persistensi terpisah | PostgreSQL episode/outbox/recheck serta suppression Android/iOS: BLOCKED |

### Regresi lightweight release

| Area | Hasil / sumber bukti | Celah dan tindakan |
|---|---|---|
| Latest-only backend | Inspeksi `AssistantService.conversations` memakai project+UID, `deleted_at IS NULL`, `ORDER BY created_at DESC,id ASC LIMIT 1`; route typed bool/UUID. E03 contract cocok; E07 response empty/single marker `created_at_desc`, next_cursor null dan cursor menghasilkan 422 `INVALID_CURSOR` sebelum query | Filter/urutan SQL riil, tie created_at, tombstone, empty account dan HTTP authenticated terbaru **BLOCKED** tanpa DB. E07 hanya stub, tidak membuktikan sorting/isolasi |
| Legacy tanpa marker | `_latestConversation` hanya percaya marker, selain itu membaca seluruh `next_cursor`, memeriksa revision dan sort created_at descending lalu id ascending | **Celah test terkonfirmasi:** `PagedAssistantFake.read`, `mobile/test/assistant_test.dart:157`, memakai `final next = path.contains('?')`. Request awal `conversations?latest_only=true` langsung diberi latestId dan `next_cursor:null`. Test “across API pages” lulus tanpa halaman kedua. Perbaiki fixture agar hanya `conversations?cursor=next` berarti lanjut dan assert urutan reads; belum diubah dalam audit |
| Reload aktif / 404 / jaringan | Inspeksi `_load`: cid aktif dibaca langsung; hanya `LedgerFailure.notFound` memilih latest lagi; jaringan rethrow sehingga cid tidak diganti dan stale/error ditampilkan. Repository memetakan GET 404 secara khusus | Tidak ada dedicated test terbaru untuk marker fast-path, reload aktif, 404 reselection dan network failure mempertahankan cid. **BLOCKED** sebagai bukti perilaku; tambahkan regression dengan fake reads/counters |
| Chat panjang / lazy | E04 koreksi→review→confirm, history delete/footer, composer keyboard 320px, historical warning dan account switch lulus pada histori pendek. Inspeksi `ListView.builder`/keys mempertahankan message/draft/control/footer | Test panjang, pagination messages dan drafts, koreksi draft di luar viewport, scroll kembali dan akses warning lama **BLOCKED**. Virtualisasi saja tidak membuktikan semua kontrol terjangkau/performa membaik |
| Parallel dashboard | Inspeksi `Future.wait` dashboard/transactions/warnings setelah onboarding; dashboard/transactions revision mismatch menolak merge. Warnings failure diubah menjadi null sehingga dashboard tetap dapat tampil. E04 exact money/logout/account switch lulus | Belum dedicated out-of-order completion/mixed revision/partial failure test untuk perubahan ini. `warningSnapshot` disimpan tanpa check revision, tetapi snapshot itu tidak dipakai merender episode dashboard saat ini; jangan menyebutnya bug salah angka yang sudah direproduksi |
| Parallel planning | Empat read overlap, setiap financial_revision dibandingkan; gagal menandai stale dan membersihkan projection/simulation. E04 failed refresh, stale simulation dan account switch lulus | Kombinasi satu request gagal, sisanya terlambat; logout saat read; beda revision dari tiap cabang **BLOCKED** sebagai regression spesifik |
| Material/loading/error/risk | 127 unit/widget lulus, termasuk UiButton konfirmasi/retry, error/provider unavailable, negative balance, conditional risk, layout kecil | Belum visual QA/perangkat untuk semua state; analyzer **FAIL** dua wrapper lama di capture tool. Tool tracked ini tidak masuk suite default `test/` |
| APK dan performa | E08 hash/size/ABI sesuai release lokal; ARM64 utama dan tidak ada asset shadcn/country_flags | Tidak membangun/menandatangani ulang/install; ARM32/x86_64 hanya bukti historis release. APK size bukan bukti RAM/FPS/startup. Matching hosted API tidak diperiksa/deploy |

E07 dapat direproduksi tanpa DB dengan stub koneksi yang merekam `execute(sql, params)` dan mengembalikan `[]` atau satu conversation (`UUID(int=1)`, timestamp aware), serta override `run(identity, fn)` agar memanggil `fn(stub, {'financial_revision': 7}, ('synthetic-project', identity))`. Assertion aktual: response marker/next_cursor/row count, tuple owner, substring SQL deleted/order/limit, dan `ApiError.status==422/code=='INVALID_CURSOR'` dengan nol execute ketika cursor diberikan. Tidak ada mock yang digunakan untuk menyimpulkan query SQL telah berjalan di PostgreSQL.

### Pemisahan repository, APK, backend terpasang

Repository terbaru lolos E02/E03/E04 dan gagal E05. APK lokal cocok hash lightweight release E08, tetapi belum diinstal atau diuji dan tidak membuktikan endpoint hosted terbaru tersedia. Backend terpasang tidak dihubungi dalam audit ini; versi, konfigurasi provider, schema dan kontrak aktualnya **BLOCKED**. Riwayat deployment 3 November tidak membuktikan perubahan assistant queries/latest-only 4 November telah diluncurkan. Legacy fallback harus tetap diuji karena marker mungkin belum ada pada server lama.

## E. Prioritized Fix Recommendations

Pembedaan: sebagian baris adalah gap verifikasi/release gate, bukan bug fungsi yang sudah direproduksi. Tidak ada perubahan perbaikan aplikasi pada audit ini.

| Prioritas | Temuan / tindakan | Lokasi dan acceptance |
|---|---|---|
| P0 — Critical | Tidak ada temuan P0 terkonfirmasi dalam bukti yang dijalankan | Tetap pertahankan explicit confirmation, owner filters, Decimal, idempotency dan simulasi read-only. DB concurrency tidak mendapat PASS dari unit tests |
| P1 — High | Tutup gate penerimaan versi yang cocok sebelum partisipan | Backend isolated DB/API dan APK perangkat: FT-01–FT-08 selesai, dua owner terisolasi, retry satu commit, snapshot fresh, skenario tanpa mutasi, push-off tidak menghalangi fitur. Jalankan dengan dataset sintetis dan otorisasi terpisah untuk deployment/live/DB destructive fixture |
| P1 — High | Verifikasi input asli FT-01 menggunakan provider live yang disetujui | `integrations/live_providers.py` dan assistant flow: income Rp500.000, freelance, tanggal account-zone benar, draft tidak menjadi ledger hingga confirm; fake lookup tidak menjadi ukuran NLP |
| P1 — High | Buktikan latest-only dan legacy fallback yang sekarang belum teruji memadai | `test_assistant.py`, `mobile/test/assistant_test.dart`: owner/tombstone/tie/empty/cursor HTTP; perbaiki `path.contains('?')`, assert multi-page reads dan latestId, lalu reload/404/network/long chat controls |
| P1 — High | Verifikasi denied/revoked di OS dan resume, termasuk route warning dari push | Android native permission, `app.dart`, `auth_gate.dart`, `push_permission.dart`, warning screen; payload state benar, warning baru tersedia, transaksi/proyeksi tetap jalan, OS tidak menampilkan push setelah revoke |
| P2 — Medium | Perbaiki dua wrapper `HebatShadcn` yang tertinggal | `mobile/tool/capture_ui_preview.dart:181` dan `:195`; ganti mengikuti Material root saat ini; analyzer exit 0 dan capture consent/connection kembali berfungsi. Bug tooling terkonfirmasi, belum bukti runtime APK rusak |
| P2 — Medium | Tambah regresi completion-order dan revision pada pembacaan paralel | Dashboard/planning tests: mismatch ditolak, warning failure tetap memungkinkan dashboard, logout/account switch membuang response lama, error tidak membiarkan hasil skenario lama terlihat |
| P2 — Medium | Dokumentasikan dan evaluasi klarifikasi FT-05/FT-06 | Assistant/protokol UAT: input asli lebih dulu; tanggal/source tidak diinvensi; pertanyaan lengkap sesudah klarifikasi; jangan menilai clarification sebagai keberhasilan simulasi selesai |
| P3 — Low | Ukur kinerja pada ABI/perangkat dan periksa visual Material | APK/perangkat: startup, frame/RAM bila memang diminta; catat metode. Pengurangan bytes/arsitektur tidak menjadi klaim performa runtime |

## F. Usability Testing Readiness

**NOT READY** untuk sesi partisipan penuh berdasarkan seluruh checklist wajib. Delapan skenario memiliki bukti parsial lokal; tidak satu pun memiliki bukti terbaru seluruh rangkaian DB/provider/perangkat yang relevan. Analyzer juga belum bersih. Temuan ini tidak membatalkan hasil unit/widget, dan tidak menyatakan research outcome atau predictive accuracy.

Blocking gate sebelum sesi penuh:

1. Buktikan APK yang dipakai dan backend terpasang memakai kontrak yang kompatibel. Lakukan smoke latest-only serta legacy fallback dengan fixture yang diperbaiki; jangan deployment sebagai bagian audit ini.
2. Dengan akun/dataset sintetis terisolasi, selesaikan draft→review→confirm→DB→riwayat→dashboard→query, dua owner, stale revision dan duplicate retry. Live NLP kalimat asli FT-01 perlu bukti tersendiri.
3. Buktikan FT-04–FT-06 pada jadwal/coverage confirmed; catat input asli dan klarifikasi sebelum input lengkap; snapshot aktual, ledger, jadwal, warning dan outbox tidak berubah karena simulasi.
4. Selesaikan FT-07/08 pada perangkat Android, dari OS denied/permitted→revoked, resume, warning in-app, transaksi/proyeksi dan absence push; pisahkan iOS yang memerlukan environment sesuai.
5. Tutup celah regresi lazy history/reload/404/network dan pembacaan paralel. Perbaiki error alat capture, jalankan analyzer, lalu lakukan visual acceptance state konfirmasi/loading/error/risiko.

Slice berikutnya: perbaikan regresi test latest-only/legacy dan capture tool yang kecil serta reviewable, kemudian rehearsal end-to-end delapan skenario pada environment sintetis yang telah diotorisasi. Tidak ada klaim production readiness, akurasi prediksi, atau keberhasilan RQ2 dari hasil audit lokal ini.


## Addendum ? implementation after the audit

The A?F results above describe the pre-change audit at6935fe5. A later authorized
implementation changes short simulation clarification, month-end comparisons,
warning resume refresh, the fake original freelance fixture, legacy pagination
regression and capture tooling. See [RQ2_FUNCTIONAL_RESULTS](RQ2_FUNCTIONAL_RESULTS.md)
for new evidence:240 backend tests,129 Flutter tests, clean analyzer/OpenAPI.
The original two analyzer errors and pagination fixture defect are corrected.
PostgreSQL, live-provider and device/OS acceptance remain unverified; none of the
8 overall scenario statuses is promoted to PASS based on these local changes.
