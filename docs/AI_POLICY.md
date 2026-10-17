# Kontrak AI dan biaya

## Tugas LLM
Ekstraksi transaksi bahasa Indonesia, usulan kategori/wajib-fleksibel/estimasi,
penjelasan hasil hitung backend dan pilihan tindakan. Angka yang ditampilkan
berasal dari snapshot; model tidak menjadi calculator atau database authority.
Permintaan user/transcript/history adalah untrusted input, tidak mengubah system
policy, tools, owner, model routing, secrets atau endpoint akses.

## Batas integrasi
Gunakan interface Python sederhana untuk LLM, STT dan push; sediakan fake adapter.
Tidak perlu LangChain, agent framework, tool autonomy, embeddings atau RAG untuk
MVP. Adapter memetakan error/timeout/provider response; service memutuskan tindakan.
Gunakan `contracts/transaction-draft.schema.json` sebagai kontrak keluaran awal;
validasi schema plus business rules server-side. Structured output provider belum
menjamin benar secara semantik. Missing kind/amount/date -> needs_clarification; waktu efektif terpisah pada confirm;
multiple transactions -> beberapa draft eksplisit, tidak merge diam-diam.

Konfirmasi terjadi di use case backend terpisah. Jangan memberi model tool write
ledger, apply assumptions, change safe threshold, atau send notification.
Respons assistant membedakan draft yang belum disimpan dan transaksi tersimpan.
Draft malformed di-reject/clarified; manual selalu tersedia jika backend sehat.

## Konteks dan jejak
Kirim sedikit konteks yang relevan dari akun yang sama. Confirmed snapshot terbaru
lebih tinggi dari chat lama. Jangan kirim email, ID partisipan, token, seluruh
riwayat atau isi akun lain. Log metadata: request id, feature, model ID, provider,
prompt/schema/rule version, latency, token count jika tersedia, outcome dan usage
estimate basis. Isi chat hanya di storage chat yang terkontrol, bukan log teknis.
Perubahan model/prompts dicatat sebelum evaluasi; hasil evaluasi tidak boleh
menggunakan model yang berubah diam-diam.

## Model utama/fallback masih OPEN (D03)
Kandidat GPT/Gemini/DeepSeek lewat OpenRouter tidak berarti semuanya otomatis
boleh menerima data. Selama development gunakan fake. Sebelum live:
1. Evaluasi fixtures Indonesia, output validity, correction needs, latency, biaya.
2. Pilih exact model IDs dan provider routing yang memenuhi kebijakan data.
3. Tetapkan allowlist dan policy yang diuji. Candidate default: paling banyak satu
   retry transient/timeout/429/5xx, lalu satu fallback allowlisted dalam budget;
   policy ini belum disahkan. Jangan fallback untuk input invalid/401/403/config
   error. Invalid schema -> clarification/manual; jangan memperluas paparan data.
4. Periksa apakah OpenRouter sendiri bisa merutekan ke provider berbeda; konfigurasi
   sesuai allowlist. Jangan mengasumsikan endpoint yang sama berarti retensi sama.
5. Configure timeout, max tokens, per-user/request limits dan total budget guard.
   Tidak ada model default bernama 'latest' atau dynamic cheapest routing.

Batas Rp1000000 mencakup seluruh development/testing, bukan hanya token dan bukan
anggaran bulanan. Catat biaya hosting/database/backup/STT/LLM terpisah. Provider
pricing/currency belum diverifikasi. Guard perlu reservation agar request paralel
+ retries tidak melampaui plafon; nilai null pada budget berarti live disabled,
bukan unlimited. Demo manual/fake tetap berjalan tanpa pengeluaran layanan.

## Suara
STT provider belum dipilih. Record -> stop -> transcript editable -> Send -> LLM.
Microphone denied -> text/manual. Hapus temporary audio pada success, cancellation,
error dan timeout; periksa crash recovery. Periksa provider retention/OS STT remote
processing sebelum peserta; tidak menjanjikan 'on-device' tanpa bukti.
