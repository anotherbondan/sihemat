# Runbook operasi Android pilot

Setup/topologi: [INFRASTRUCTURE](INFRASTRUCTURE.md); commands dan rollout detail:
[deploy/README](../deploy/README.md). Bukti lokal/hosted/APK: [STATUS](STATUS.md).
Jangan menyamakan historical rollout success dengan health saat ini.

## Tanggung jawab dan rahasia
Backend: API, migrations, worker/satu Beat, DB, provider dan backup/retensi.
Flutter: build/signing, certificate, APK dan device acceptance. User: billing,
participant access, disclosure/research completion dan research-material retention.
Firebase Admin/OpenRouter/FCM/DB/Redis secrets berada di private runtime environment;
keystore dan password disimpan privat, tidak dalam Dart/assets/docs/logs.
Android SpeechRecognizer tidak memerlukan backend Cloud STT identity.

## Setup dan deployment
Gunakan README backend/mobile dan locked dependencies. Default local adapters fake;
profile/domain memerlukan installed migrations dan auth/consent yang sesuai.
Deploy hanya dalam task authorization: pilih named commit, checks relevan, pastikan
backup tersedia, stop old Beat sebelum replacement/migration, verifikasi tidak ada
scheduler overlap; API readiness/migrations dahulu, worker lalu satu Beat.
Jangan menghapus volume atau reverse migrations otomatis saat gagal; gunakan
prosedur compatible rollback pada deploy README. HTTPS/readiness/auth/OpenAPI parity
bukan bukti Google login, two-owner isolation atau participant acceptance.

## Provider, backup dan retensi
Ikuti [AI_POLICY](AI_POLICY.md): reviewed bounded fallback, renewed notice,
exact usage accounting tanpa application budget blocking. Pantau actual provider
credit/key limits dan biaya hosting; jangan memakai tarif snapshot sebagai live.
Railway backup pernah ditolak karena Pro-only. Buktikan fasilitas/otorisasi biaya
sebelum mengandalkannya; restore hanya ke lingkungan terisolasi, lalu replay
deletion tombstones dan uji expiry/purge. Jangan menimpa DB peserta untuk rehearsal.
Study completion date harus eksplisit; retensi maksimum 30 hari, operational
purge completion+29 hari adalah default. Provider retention perlu bukti tersendiri.

## Insiden dan handoff
DB gagal → error jujur, tidak offline success; AI gagal → manual/deterministic;
push ditolak/FCM gagal → in-app warning tetap tersimpan. Periksa owner/revision pada
retry/job; hindari log raw chat/identity/secret. Catat commit/build/config/device,
commands/results, blockers dan next slice. Gunakan [UAT](UAT_CHECKLIST.md) sebelum
participant handoff; jangan mengarang hasil penelitian atau skor usability.
