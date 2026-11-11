# Penataan dokumentasi — 11 November 2026

## Perubahan
- 53 laporan historis dipindahkan dari docs/root ke archive; tanggal, perintah
  dan hasil asli tetap historis. Tautan direlokasi dan penanda arsip ditambahkan.
- AGENT_WORKFLOW dan TEAM_WORKFLOW dihapus; aturan unik yang masih berlaku
  digabungkan ke root AGENTS, prompt task dan runbook. Jadwal Oktober bukan tugas aktif.
- STATUS dipangkas 332 menjadi 41 baris, rencana M0/jadwal lampau diganti backlog
  acceptance, indeks konteks dan INFRASTRUCTURE ditambahkan.
- Riwayat DECISIONS dipertahankan terpisah; keputusan efektif dan kebijakan AI,
  API, UX, runbook, kualitas, UAT serta README/scoped instructions diselaraskan.
- FT-01–08 beserta kriteria, integrasi, data dan pemeriksaan arithmetic tetap di
  SKENARIO_CHECK; wrapper prompt dan format laporan berulang dibuang.
- Required paths checker memakai indeks/infra sebagai pengganti panduan dihapus;
  pemeriksaan rahasia, tautan, JSON dan fixture tidak dilemahkan.

## Pemeriksaan aktual
CWD root, Windows/PowerShell, Python proyek 3.13.7 dengan izin di luar sandbox
karena akses executable Python ditolak sandbox; Python global tidak tersedia.

| Perintah | Hasil |
| --- | --- |
| `.\backend\.venv\Scripts\python.exe scripts/check_prep.py --workspace` | PASS: 37 paths, semua local Markdown links, instruction budget, fake defaults/JSON, 12 referensi arithmetic, 10 NLP shapes |
| `.\backend\.venv\Scripts\python.exe -m unittest discover -s tests -p test_prep_safety.py` | PASS: 7 tests |
| `git diff --check` | PASS |

Tidak menjalankan aplikasi tests/build, provider, migrasi, deployment atau device UAT
karena tidak ada perubahan aplikasi. Tautan checker tidak memvalidasi path dalam
code fences atau keberadaan artefak build historis. Tidak ada klaim health hosted
saat ini atau kesiapan peserta. Next slice: audit kompatibilitas lokal/hosted sesuai
[rencana](../IMPLEMENTATION_PLAN.md).
