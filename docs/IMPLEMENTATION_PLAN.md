# Rencana pengembangan lanjutan

Menggantikan jadwal Oktober dan instruksi scaffold M0. Keadaan dan bukti aktual:
[STATUS](STATUS.md). Kerjakan satu slice per tugas.

| Urutan | Slice | Acceptance |
| --- | --- | --- |
| 1 | Kompatibilitas backend/klien terbaru | Catat commit lokal/hosted, parity OpenAPI, kebutuhan route report/projection/assistant; laporkan mismatch tanpa mengubah hosted saat audit |
| 2 | Rilis Android sesuai backend | Setelah backend sesuai dan tugas rilis diotorisasi: checks relevan, signed split APK, commit/config/version/certificate/checksum tercatat tanpa rahasia |
| 3 | Rehearsal perangkat dan dua owner | Fresh Google login, restore/logout/switch, voice/text/review/confirm, pagination, FT-01–08, denied/revoked push, resume/restart dan warning recovery; expected/actual tercatat |
| 4 | Evaluasi provider sintetis | Dengan otorisasi live terpisah: pin prompt/model/provider/notice, nilai schema/semantik, correction, outage/fallback, latency dan usage; tanpa data peserta atau klaim akurasi umum |
| 5 | Backup/restore/purge dan readiness | Buktikan fasilitas backup tersedia, restore terisolasi, deletion replay/expiry, consent/ownership/retensi sebelum participant acceptance |

## Penyelesaian slice
Baca root/scoped AGENTS dan konteks task → acceptance → perubahan minimal → checks
nyata → update STATUS dan bukti bertanggal di archive. Template tugas/review: prompts.
Pilihan bermakna masuk DECISIONS sebagai CONFIRMED/DEFAULT/OPEN. Tidak menciptakan
deadline atau kebijakan finansial baru. Fake/data sintetis untuk pekerjaan lokal;
unit tests bukan UAT. Studi tujuh hari dimulai setelah delivery diterima.
