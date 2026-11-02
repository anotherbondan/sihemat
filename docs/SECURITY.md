# Data, akses dan operasi

## Identitas dan authorization
Google sign-in uses Firebase Authentication (D02). API domain accepts a Firebase
ID token via Authorization: Bearer; FastAPI verifies signature, issuer, audience,
expiry and revoked/disabled identity handling with the configured Firebase project.
Derive current_user/owner from verified UID, never body/query/header user_id.
Do not accept Google access tokens, custom Firebase tokens or an unverified JWT
decode as equivalent ID-token verification. Credential tokens never enter logs.
Fake identity hanya pada test/development yang fail-closed di deployment peserta.

User decision2 Nov2026: UAT accepts all verified Google accounts using explicit
`FIREBASE_ALLOWED_UIDS=*`. A comma-separated UID list still provides restricted
mode; an empty live setting fails startup. The wildcard changes pilot membership
only, after Firebase token/project/expiry/revocation and Google-provider checks.
Each account still accepts the participant notice and accesses only its own data.

Seluruh transaksi, draft, asumsi, snapshots, chat, warnings, device tokens, jobs,
exports dan cache entries di-scope owner. Uji A tidak bisa akses ID milik B pada
read/update/delete/confirm, termasuk job results. UUID acak bukan authorization.
Tidak ada public admin endpoint/raw database browser pada deployment peserta.
Backend developer owns operations; user owns research, supported by backend.
No raw application-data research exports. Questionnaires/interviews remain separate.

## Rahasia dan jaringan
DB/Redis/OpenRouter/FCM credentials hanya backend/server environment. `.env`
di-ignore. `.env.example` berisi placeholder. Jangan menyalin secrets dari host,
log, fixture, prompt atau commit history ke output agent. HTTPS untuk layanan
peserta; HTTP loopback development bukan klaim deployment aman. Token login
mobile disimpan lewat secure OS-backed storage; jangan memakai shared preferences
biasa untuk secret. Error response generic + request_id; jangan bocorkan SQL/stack.

## Minimasi, log dan provider
Tidak ada integrasi kredensial bank/PIN/kartu. Tidak ada penyimpanan permanen audio.
Jangan mengirim isi finansial ke analytics/crash logs. Teknis log metadata saja;
riwayat chat disimpan eksplisit di DB dengan access control, bukan logging sink.
Pakai synthetic fixtures. Dokumen sumber penuh tidak disertakan karena tidak
perlu untuk context harian dan mengandung identitas penulis.
Provider data policies dibaca/didokumentasikan sebelum live; penghapusan DB tim
bukan jaminan penghapusan provider. Pastikan pemberitahuan/persetujuan pemrosesan
suara dan AI mencerminkan provider yang benar-benar digunakan.

## Siklus hidup
Chat deletion menghapus messages dan pending context/drafts yang bersumber dari
chat tersebut; confirmed transactions/assumptions tetap ada. Task in-flight harus
memeriksa deletion/tombstone revision sebelum menyimpan hasil agar chat tidak
muncul kembali. Account deletion mencakup domain data, device tokens, job outputs,
cache dan outbox milik owner; hentikan job yang akan merekonstruksi data terhapus.

Operational data direncanakan dihapus <=30 hari setelah penelitian dinyatakan
selesai, termasuk backup yang dikelola tim (bukan 30 hari sejak registrasi).
Sebelum peserta: tetapkan research_completed_at dan retention policy; inventaris
DB, caches, queue payload, logs, exports, backups dan temporary audio. Simpan
payload job minimal IDs. Backup restore wajib menerapkan deletion ledger sebelum
akses dibuka; crypto-erasure hanya boleh diklaim jika mekanismenya benar ada.
Research dataset pseudonymous disimpan terpisah. Pada2 Nov2026 pemilik penelitian
menetapkan retensi kuesioner/transkrip maksimal30 hari setelah riset dinyatakan
selesai (D09), terpisah dari penghapusan operasional; backend tidak otomatis
menghapus bahan penelitian yang disimpan di luar aplikasi.
Jangan menghapus data nyata dari environment pengguna sebagai 'test'; siapkan dry
run, synthetic acceptance evidence dan jalur operasional terotorisasi.

## Push
FCM payload minimum: generic message + opaque warning/event ID, tanpa nominal,
pola pendapatan atau isi transaksi di lockscreen. Deep link memuat detail melalui
API terautentikasi. Token terikat owner+device dan dicabut saat logout/account
delete. Recheck preferensi dan izin terakhir sebelum enqueue/dispatch. Revocation
OS terdeteksi saat aplikasi memperoleh status terbaru, bukan server omniscient.

## Gate peserta (bukan syarat local fake development)
Authentication+ownership tests, ledger/projection correctness, no auto-commit,
push-off UAT, provider policies, consent, PIC, backup/restore dan purge plan,
secrets/TLS, cost controls dan dokumentasi keterbatasan harus memiliki evidence.
Gate ini menerapkan kebutuhan laporan, bukan bukti riset telah dilakukan.

## M3 history deletion implementation

Conversation/message/draft queries and mutations use the verified project+UID.
Provider inputs receive only current text and minimal server date context, not
identity or full history. Technical metadata stores no raw chat/provider errors.

Deletion physically removes sourced messages and all advisory draft payloads, then
keeps a minimal conversation tombstone. Provider completion rechecks that tombstone
under the same owner lock, so delayed output cannot resurrect history. Advisory
receipts retain request hashes and opaque references; replay cannot restore deleted
payloads. Confirmed transactions, their user-reviewed category/source/classification,
and financial receipts remain independent of chat deletion. Account-wide purge,
managed backups and declared-study-completion retention enforcement remain M7.
