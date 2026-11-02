# Android pilot research protocol

Owner: user/research lead; backend developer supports operations; Flutter developer
supports installation/UAT. This is a draft procedure for owner review, not ethics
approval, consent already collected, or evidence of a completed study. Seven study
days follow delivery, after every [release gate](QUALITY.md) has evidence.

## Before enrollment

Research owner approves final disclosure/consent version, withdrawal procedure,
questionnaire/interview storage/access and any institutional review obligations.
Contact Rasyad (rasyad.zulham@ui.ac.id) and a maximum30-day questionnaire/interview
retention after declared completion were confirmed on2 Nov2026. Other unverified
research/release gates remain open; do not recruit until resolved.
Store participant-to-study-code mapping separately with restricted
access. Do not export raw application transactions, chat, transcripts or balances
for research. Collect questionnaires/interviews separately and minimize financial
details; redact unsolicited identifiers. Do not invent responses or scores.

Provide approved participant Google identities via a private access process, not
fixtures/commits. Confirm signed APK, HTTPS backend, tested commit, cost headroom,
restore/deletion evidence, operator availability and installation instructions.
Walk through synthetic UAT first. A failed gate postpones participation.

## Participant disclosure and acknowledgement

Suggested Indonesian text to finalize with the research owner:

"HEBAT adalah prototipe penelitian untuk membantu memahami arus kas. Proyeksi
bergantung pada data dan asumsi yang Anda konfirmasi, dan bukan jaminan kondisi
keuangan. Periksa draf sebelum menyimpan. Jangan masukkan PIN, kredensial bank,
atau informasi orang lain. Partisipasi bersifat sukarela; Anda dapat berhenti dan
meminta penghapusan akun melalui pengaturan atau peneliti."

Explain the actual deployed provider chain before acceptance: Google/Firebase
for sign-in and Railway for backend/storage. Current deployment settings use fake
LLM/push adapters; OpenRouter/the selected model route and real FCM must not be
presented as active until explicitly configured and verified. Android uses the
device's SpeechRecognizer service for voice, which may process audio remotely.
Only send minimum necessary context. Provider
processing/retention can differ from application deletion; do not promise external
erasure without verified terms/settings. Publish the actual route, region, enabled
data settings and policy links after review; none are verified by this document.

"Suara bersifat opsional. Rekaman dibatasi 55 detik dan diproses oleh layanan
pengenalan suara Android, yang dapat mengirim audio ke server penyedia.
Aplikasi tidak menyimpan audio secara permanen. Transkrip dapat Anda edit
sebelum menekan Kirim. Notifikasi juga opsional; menolaknya tidak menghalangi
pencatatan atau peringatan di aplikasi."

Separate study consent, application disclosure acknowledgement and optional voice/
push choices. Log version and server timestamp through the API; OS permission
is not study consent. A newly changed disclosure requires acknowledgement before
affected provider calls. Retain only necessary acknowledgement/deletion evidence.

The [environment text](../deploy/participant-notice.json) matches the current
fake-provider setup and incorporates the owner's confirmed contact and30-day
questionnaire/interview retention. It does not establish study/release acceptance
or external ethics approval. Provider activation requires updated wording/version
and renewed participant acknowledgement.

## Installation and seven-day procedure

1. Research owner supplies the verified APK/checksum, backend version and contact.
   Participant installs, uses approved Google account and reads/accepts disclosure.
2. Explain recorded balance/time anchor, schedule uncertainty and user threshold.
   Demonstrate manual entry, editable AI draft and simulation with synthetic data.
3. Participant uses the prototype voluntarily for seven days. Text/manual remain
   available when voice/AI budget is exhausted; record provider outages as product
   limitations without collecting raw input in research logs.
4. Research owner checks support channel daily and records only study-code,
   task/error category, date, app version and resolution. No raw application export.
5. At study end administer the approved questionnaire consistently, then interview
   about clarity, usefulness, uncertainty, correction effort, push-off experience
   and spending considerations. Obtain separate permission before interview recording.
6. Record actual responses/missingness; compute questionnaire scores using its
   approved method only. Unit tests and UAT are not usability/research results.

## UAT and completion

Use two synthetic accounts and fixed inputs: manual create/edit/delete, freelance
income 500000 through draft review, monthly/category summary, next-month forecast,
purchase simulation 500000, selected expense reduction 200000/month, push denied
then revoked, provider outage, chat deletion preserving ledger and account deletion.
Record expected/actual, device/OS, build/commit, API version, date, evidence and
pass/fail. Financial expectations use backend fixtures, never UI arithmetic.

Research owner explicitly declares research_completed_at (timezone-aware). Backend
operator schedules operational purge no later than 30 days after that declaration,
covering team-managed backups and restored copies; verify via synthetic dry run.
Account deletion requests do not wait for study completion. User owns separate
questionnaire/interview retention and deletion decisions; record their exact dates
before enrollment. [RUNBOOK](RUNBOOK.md) owns operational execution/evidence.
