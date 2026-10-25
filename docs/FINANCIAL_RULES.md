# Aturan finansial - v0.1 baseline engineering

R01-R16 berasal dari laporan. Detail representasi/arithmetic berikut merupakan
engineering defaults E yang diusulkan agar implementasi dapat deterministik.
Catat perubahan makna di DECISIONS sebelum mengganti perilaku/fixture.

## Uang dan waktu
- Baseline satu aggregate balance per akun, IDR; multi-wallet/multi-currency ditunda.
- API memakai decimal string kanonis dua angka pecahan, mis. `"25000.00"`.
  Python Decimal, PostgreSQL NUMERIC(20,2), batas maksimum eksplisit yang sama di
  schema dan DB. Jangan float/double. Flutter memperlakukan nominal sebagai string
  atau integer minor units, format tampilan terpisah dari representasi domain.
- Transaction amount harus >0; kind income/expense menentukan arah. Saldo dan
  hasil proyeksi boleh negatif. Opening balance dan threshold boleh nol; saldo
  pembuka boleh negatif. Tidak ada rounding diam-diam terhadap digit berlebih.
- Timestamps ISO 8601 dengan offset, persist UTC. Timezone profil baseline
  Asia/Jakarta; date UI/schedule dievaluasi di timezone profil. Relative date
  ditafsirkan terhadap reference timestamp server, ditampilkan sebelum confirm.
- Opening balance mempunyai opening_at. Current balance = opening balance + net
  confirmed non-deleted transactions dengan opening_at < occurred_at <= as_of.
  Tx <= opening_at ditolak pada baseline (jalur impor sejarah belum ada); future
  tx diarahkan menjadi schedule/proposal, tidak dianggap uang sudah diterima.
  Mengubah opening anchor adalah aksi eksplisit tervalidasi, bukan edit otomatis.

## Forecast
- Snapshot menyimpan as_of, financial_revision, rule_version, timezone dan asumsi.
  B0 = current balance. Tiap tanggal future: B[d] = B[d-1] + expected income[d]
  - expected expenses[d]. Same-day baseline menghitung net harian dan diberi label
  granularitas harian; jangan menjanjikan cukup dana sepanjang intraday.
- 30 hari = next 30 local dates dari as_of, termasuk tanggal terakhir; 3/6/12 bulan
  menggunakan penambahan bulan kalender, clamp tanggal ke hari terakhir bila perlu.
  Ini baseline usulan. Dilarang menyamakan 3 bulan selalu 90 hari.
- Hanya asumsi/schedule yang dikonfirmasi digunakan. Sumber/ketidakpastian dan
  tanggal diperlihatkan; no data != zero expense. Input kurang -> needs_review,
  bukan proyeksi aman palsu. Tidak ada confidence persentase tanpa kalibrasi.
- Recurrence eksplisit saja; hadiah lomba/pendapatan satu kali tidak berulang
  otomatis. AI usul pola baru; pengguna mengonfirmasi sebelum baseline berubah.
- Setiap scheduled occurrence memiliki identity (schedule_id, occurrence_on).
  Actual yang merealisasikannya harus memiliki explicit allocation. Deduct only
  fulfilled amount dari expected remaining; tidak menghitung actual+full planned
  sekaligus. Jangan auto-match hanya dari nominal/kategori/tanggal yang mirip.
  Baseline: satu occurrence dapat memiliki beberapa partial allocations, jumlah
  allocation tidak melebihi planned; selisih actual tidak dianggap recurrence.
- Past-due expected income tidak digeser diam-diam ke besok atau dianggap diterima.
  Tampilkan perlu konfirmasi jadwal. Past-due expense juga perlu review; jangan
  dihilangkan diam-diam dan kemudian menyatakan proyeksi lengkap/aman.
- Deleted/edited transaction memperbarui allocations dalam transaksi DB yang sama
  dan menaikkan revision. Invalidate forecasts, simulations dan risk evaluation.

## Simulasi
Pembelian 500000 mengurangi occurrence skenario satu kali; pengurangan 200000 per
bulan mengurangi expense assumptions yang dipilih pengguna pada jadwalnya.
Jangan menghasilkan pengeluaran negatif atau mengganti seluruh kategori tanpa
konteks. Jika tidak jelas pengeluaran mana yang dikurangi, minta klarifikasi.
Respon baseline vs scenario, assumptions, delta dan snapshot revision. Simulasi
read-only tidak memicu ledger/assumption writes atau push. Apply changes adalah
aksi baru yang dikonfirmasi dengan expected revision.

## Warning
- CURRENT_BELOW_SAFE: current_balance < safe_balance.
- FORECAST_BELOW_SAFE: ada nilai forecast dalam 30 hari < safe_balance, dari
  snapshot yang cukup lengkap. Equality tidak memicu kedua aturan ini (E default).
- Jika input tidak cukup, tampilkan data-needs-review; jangan simpulkan tidak ada
  risiko. Risk faktual current balance tetap bisa dihitung tanpa forecast lengkap.
- CASHFLOW_DETERIORATED (confirmed user plan, D07): a confirmed financial change
  creates a new 30-day shortfall or moves the first shortfall date earlier.
  Compare complete before/after forecasts at the SAME reference timestamp,
  timezone, 30-day horizon, rule version and safe threshold. Shortfall uses the
  strict `< safe_balance` rule above. If old has no breach and new does, trigger;
  if both breach, trigger only when new first date < old first date. A deeper
  balance on the same date, a later first date or elapsed time alone does not
  trigger. Incomplete old/new data -> needs_review, not a claimed comparison.
  Threshold-only/preference changes recompute ordinary risk, not deterioration.
  Persist comparison basis with the event; daily refresh does not manufacture
  a financial-change event. Resolve deterioration when complete current forecast
  no longer breaches; further changes update the existing active episode (D11
  implementation default), not new push episodes for every edit.
- Warning ditulis backend terlepas dari izin push; choice jenis warning mengatur
  cara interupsi, bukan mematikan perhitungan dasar/akses risiko di dasbor.
- Stable episode: satu warning aktif per owner+rule; perubahan detail mengupdate
  episode, recovery resolves; breach baru setelah recovery membuat episode baru.
  Worker retry tidak membuat duplicate. D07: recompute after relevant confirmed
  changes and daily at 08:00 WIB (Asia/Jakarta), using shared backend services.
  Persist warning immediately even during quiet hours. Push only new/reopened
  episodes, at most once per owner+warning type per rolling 24 hours across
  devices. Defer during [21:00, 08:00) WIB, then recheck current episode, revision,
  preference, permission and cooldown. Recovery before dispatch cancels pending
  delivery. A delayed push does not create a new episode; no default snooze.
  Claim outbox attempts atomically; uncertain provider acknowledgement must not
  cause concurrent/retry sends to bypass the limit. OS delivery is not guaranteed.
- Push outbox hanya jika enabled, device known-permitted, eligible episode dan
  policy terkonfigurasi. Unknown/denied/revoked tidak eligible. Selalu recheck
  eligibility sebelum dispatch; stale permission tidak bisa diketahui server
  seketika, refresh pada app resume. Jangan menjanjikan OS menampilkan setiap push.
