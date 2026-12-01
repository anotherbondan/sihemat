# Kebijakan AI dan suara efektif

Keputusan [D03/D04](DECISIONS.md) dan kode runtime menjadi dasar implementasi;
[riwayat](archive/DECISIONS_HISTORY.md) tidak boleh mengaktifkan policy yang diganti.

## Batas authority dan konteks
LLM adalah advisory: ekstraksi transaksi Indonesia dan evidence selection untuk
penjelasan, bukan calculator/ledger authority. Strict schema/business validation
server-side; partial/ambiguous input meminta clarification. Draft tetap editable,
memerlukan review dan confirm terpisah, revision/idempotency dan owner filter.
Kontrak: [transaction draft](../contracts/transaction-draft.schema.json).
Tidak ada model tool untuk ledger/assumptions/threshold/push write.

Confirmed snapshot terbaru mengalahkan history lama. Static Indonesian student
vocabulary/examples tidak menambah identity/history akun ke extraction. Penjelasan
finansial memakai minimum computed snapshot; model memilih evidence IDs, backend
validates/renders claims. Outage mempertahankan jawaban deterministik/manual.
Structured display dibuat backend dari snapshot yang sama, bukan prose parsing UI.
Jangan kirim email/token/identity/full ledger/history atau data owner lain.
Log metadata outcome/version/latency/usage saja, bukan chat mentah/secret.

## Provider dan biaya
Development/tests default fake. Live primary google/gemini-2.5-flash-lite via
Google AI Studio/OpenRouter. User approved bounded fallback 3 Nov:
deepseek/deepseek-v4-flash via deepinfra/fp8, ZDR=true, data_collection=deny,
reasoning disabled. Maksimum satu additional attempt pada timeout/unavailable
atau HTTP 408/429/500/502/503/504/529; tidak untuk auth/billing/privacy/schema
atau validation failure. Tidak retry model yang sama atau provider auto-fallback.
Missing credentials/config tidak boleh memilih provider lain diam-diam.
Reviewed routing dan participant notice baru diperlukan saat processor berubah.

User menghapus runtime lifetime/daily/request budget blocking dan max-price filter
3 Nov. Legacy caps tidak menghambat runtime; exact durable usage accounting tetap
berlaku per attempt. Provider credit/key limits tetap eksternal; jangan membaca
harga historis sebagai harga kini. Paid evaluation/live calls memerlukan task
authorization dan configured credentials, bukan otomatis karena adapter tersedia.

## Voice Android
Native SpeechRecognizer id-ID, visible limit 55 detik; record → stop → editable
transcript → explicit Send → AI draft → review → confirm. Stop/timeout tidak
mengirim otomatis. voice_transcript adalah provenance teks; tidak ada upload
audio/backend Cloud STT pada jalur Android ini. Tidak menyimpan audio permanen;
cleanup cancel/error/timeout/navigation, permission denied memberi teks/manual.
Default recognition service dapat memakai remote processing; jangan menjanjikan
on-device/privacy provider tanpa bukti. iOS adalah gate terpisah.

## Verifikasi
Fake evaluator/schema tests bukan akurasi live. Evaluasi sintetis yang ditinjau
mencatat model/provider/prompt/schema/version, validity, semantik, correction,
latency, usage, failure/fallback dan minimization. Full live/physical acceptance
belum lengkap: [STATUS](STATUS.md), [QUALITY](QUALITY.md).
