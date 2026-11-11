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

## M4 confirmed plan and implementation (26 Oct 2026)

The M4 user plan confirms once/daily/weekly/monthly schedules, conditional forecasts
with needs_review, all four calendar horizons, explicit partial realization and
read-only scenarios. These supersede the earlier "usulan" wording for the M4 scope;
other D06 engineering defaults remain distinct from research findings.

Monthly recurrence always derives from first_on: Jan31 -> Feb28/29 -> Mar31.
Rule edits take effect tomorrow in the profile timezone by original occurrence date;
historical unpaid obligations remain. Stop is a versioned cancellation of future
plans. Rescheduling changes due_on while preserving (schedule_id, occurrence_on).
Closing a remainder requires an explicit reason; reopening restores amount minus
allocations. A moved already-due obligation must be reviewed before a rule edit can
remove its future original identity. Allocated occurrences cannot disappear or
change direction; reductions cannot fall below realization.

B0 includes all confirmed actual transactions through the one server as_of.
Future uses only occurrence amount minus explicit realization (or zero for a closed
remainder). An actual above the plan affects B0 in full, while fulfillment is capped
at the plan. Deleting the actual releases its allocations in the same transaction;
an explicitly closed remainder stays closed. No date/category/amount auto-match.

Each direction requires confirmed_through coverage for the requested horizon.
No numeric schedules requires explicit no_known_schedules or unknown_details;
unknown details always keep the forecast incomplete. Today/overdue unpaid items
appear separately and are never rolled forward automatically. Future balances,
minimum and conditional first breach are still shown, but forecast risk is null.
Minimum excludes B0; current risk remains independently factual. Equality to the
safe threshold is not a breach. A null threshold gives null risk.

Simulation Rp500000 is one extra future expense. Rp200000/month reduces each
selected monthly occurrence, including an explicitly moved occurrence, without
reducing allocated money. Baseline/scenario are evaluated with identical basis;
D07 compares their 30-day projections independently of the display horizon.
Persisted event/episode lifecycle and optional push are implemented in warning/notification
services; see API and STATUS for contracts and evidence.
