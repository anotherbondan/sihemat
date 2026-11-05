# Kontrak AI dan biaya

5 November financial explanations: projection/simulation queries send a minimum
computed snapshot to configured primary/bounded fallback after renewed consent.
The model selects evidence IDs; backend validates and renders financial claims.
Provider failure retains deterministic answers. No identity, full ledger or full
history is sent. See [evidence](FINANCIAL_REASONING_RESULTS_2026-11-05.md).

3 November later user override: primary model stays Gemini Flash Lite; an
explicitly enabled DeepSeek V4 Flash fallback through pinned DeepInfra is now
allowed for availability failures only, bounded to one extra attempt. This
supersedes historical blanket no-model-fallback statements below. Provider
auto-fallback remains off. The fallback requires reviewed configuration, ZDR,
no training routing and fresh notice acceptance. Full backend validation still
applies to both models; the provider receives a structural schema with typed
enums instead of the authoritative contract's complex value/length constraints.

3 November user override: application budget blocking is removed from current
code, superseding the lifetime/daily/request enforcement requirements below.
Legacy caps, old disabled flags and uncertain spending no longer stop LLM calls;
OpenRouter max-price routing filters are removed. Durable exact usage accounting,
reviewed routing/privacy, no same-model retry or uncontrolled provider fallback, and explicit transaction
confirmation remain. Provider-side credit/key limits still apply. Source changes
alone do not establish that Railway has been redeployed.

Current update (2 November): [release features](MVP_RELEASE_RESULTS.md) implement
explicit OpenRouter routing and durable PostgreSQL USD reservation/reconciliation,
plus optional FCM HTTP v1. Fake adapters remain default. No live evaluation, price
or privacy approval is implied by local tests. Native Android SpeechRecognizer is
present with a visible55s limit, editable transcript and explicit Send; no backend
audio upload or Cloud STT is used. `voice_transcript` is now accepted as text
provenance. Dated M3/M6 absence statements below describe those earlier checkouts.
The configurable human notice version plus its content/provider fingerprint must
be accepted explicitly before participant domain routes. See
[configuration and live gates](../deploy/README.md).

## Tugas LLM
5 November local language update: versioned static Indonesian student vocabulary,
HEBAT context and structured examples now guide primary/fallback extraction.
No account history or identity is added. Informal chat intents remain bounded
deterministic routing. See [language evidence](INDONESIAN_LANGUAGE_RESULTS_2026-11-05.md);
local fake checks do not establish real-model semantic accuracy.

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

## Model and routing (D03, confirmed user delivery plan)
Use `google/gemini-2.5-flash-lite` through OpenRouter, with US$5 total credit limit,
subject to synthetic evaluation. Automatic model AND provider fallback disabled.
No alternate model on exhaustion/failure/missing key. Development/tests use fake.
Before live:
1. Evaluasi fixtures Indonesia, output validity, correction needs, latency, biaya.
2. Pin the selected model, exact upstream provider allowlist and privacy settings.
3. Test fail-closed routing with automatic provider/model fallback off. Retries
   require fresh budget reservation and bounded policy; do not retry invalid input,
   401/403/config errors blindly. Invalid schema -> clarification/manual.
4. Periksa apakah OpenRouter sendiri bisa merutekan ke provider berbeda; konfigurasi
   sesuai allowlist. Jangan mengasumsikan endpoint yang sama berarti retensi sama.
5. Configure timeout, max tokens, per-user/request limits dan total budget guard.
   Tidak ada model default bernama 'latest' atau dynamic cheapest routing.

Batas Rp1000000 mencakup seluruh development/testing, bukan hanya token dan bukan
anggaran bulanan. Catat biaya hosting/database/backup/STT/LLM terpisah. Provider
pricing/currency must be recorded at integration. Guard perlu reservation agar request paralel
+ retries tidak melampaui plafon; nilai null pada budget berarti live disabled,
bukan unlimited. Demo manual/fake tetap berjalan tanpa pengeluaran layanan.

## Suara
Android `SpeechRecognizer` default recognition service, Indonesian id-ID, is the
Android prototype path. It is not assumed to be on-device or universally backed by
Google; service availability and remote-processing/retention behavior must be
disclosed and tested. Visible recording timer stops at 55 seconds. Record -> stop -> transcript editable
-> explicit Send -> LLM -> draft review -> confirm. Transcription is separate
from assistant submission and cannot commit anything. Server validates actual audio
duration/size/format; client timer alone is not a billing guard. Exhaustion leaves
text/manual entry. API version/region/rate/billing granularity and project data
service availability and provider data-logging settings must be recorded and
verified before participant activation. iOS voice remains a separate adapter gate.
Microphone denied -> text/manual. Hapus temporary audio pada success, cancellation,
error dan timeout; periksa crash recovery. Periksa provider retention/OS STT remote
processing sebelum peserta; tidak menjanjikan 'on-device' tanpa bukti.

## M3 local fake boundary (26 Oct 2026)

Implemented provider schema/domain validation, separate editable drafts and explicit
atomic confirmation. The runtime adapter is fake-only and recognizes the10 synthetic
NLP examples in tests/fixtures/nlp_cases.json, with server-provided local date context.
Unrecognized input asks for clarification. No money arithmetic, SQL, ledger access,
action routing or ownership data is available in the adapter. Multiple extracted
items create separate drafts; user follow-ups are corrected in the form, not inferred
from a full conversation history. There is no measured general NLP capability.

Provider malformed output/exception is converted to an unavailable assistant reply,
without raw errors in storage/logs and without financial effects. Metadata includes
fake model, prompt/schema/rule version, latency and outcome; no fabricated token cost.
Insight bypasses extraction and uses the current deterministic dashboard snapshot.

Drafts expire30 minutes after server reference time (engineering default, not a
research-approved product choice). Date-only proposals have visible default effective
time; same-anchor-date ambiguity requires a timestamp. Reviewing the unchanged time
retains date_proposal provenance. Financial changes require renewed draft review and
confirmation. Input_kind=voice_transcript is deliberately rejected until M6 consent,
audio/STT and explicit transcript Send are implemented.

D03 live provider/model routing, privacy evidence, synthetic real-model evaluation,
durable live usage reservation/budget enforcement and retry/recovery remain open gates. Unsupported
live configuration still fails closed. No missing key can activate another provider.

## M6 local provider readiness (1 Nov 2026)

`uv run python -m app.evaluation.llm_eval` from backend validates all ten synthetic
fixtures against the checked-in draft contract and semantic expectations using
FakeLlm only. Runtime assistant uses the same schema+domain validator. Invalid
output, provider exceptions and TimeoutError return unavailable/manual fallback;
there is no automatic retry or alternate provider. This does not implement a
transport timeout for a live adapter. No live accuracy or provider privacy claim.

The isolated in-process Decimal cost guard supports reserve/settle/release with
atomic thread locking, idempotent attempt IDs and null/zero caps disabled. Expired
uncertain reservations consume their maximum until actual usage is reconciled;
release is only for known unbilled failures/cancellation. It is not wired to fake
or live providers. Persistence across workers/restarts, actual rates, billing
granularity, live caps and routing/privacy review remain activation gates.

Voice context in the M6 request was ahead of this checkout: Android SpeechRecognizer
is absent and input_kind remains text-only. Planned disclosure must explain that
SpeechRecognizer can use device/remote services according to device configuration;
no on-device guarantee, no permanent application audio, transcript edit + explicit
Send before drafting. Consent/native audio cleanup and iOS remain separate gates.
Evidence and data minimization/retention limits: [M6_RESULTS](M6_RESULTS.md).
