# SIHEMAT

Prototipe riset Flutter Android/iOS dan FastAPI untuk mahasiswa berpendapatan
fluktuatif. Backend menghitung ledger, proyeksi, simulasi dan warning secara
deterministik; AI hanya memberi draft/advisory yang perlu konfirmasi pengguna.

Mulai dengan [AGENTS](AGENTS.md), [STATUS](docs/STATUS.md), lalu slice pada
[rencana lanjutan](docs/IMPLEMENTATION_PLAN.md). [Peta dokumentasi](docs/README.md)
memilih konteks sesuai tugas; [arsip](docs/archive/README.md) bukan instruksi aktif.

## Pengembangan
- [Backend](backend/README.md): dependencies terkunci, API, migrasi, worker/tests.
- [Mobile](mobile/README.md): Flutter, emulator/device, konfigurasi dan signing.
- [Infrastruktur](docs/INFRASTRUCTURE.md): PostgreSQL/Redis lokal dan Railway.
- [Deployment](deploy/README.md), [runbook](docs/RUNBOOK.md), [checks](docs/QUALITY.md).

Preview sintetis di laptop: `./run_flutter_design.ps1` dari root; DESIGN_MODE
hanya preview, bukan bukti backend/login/native voice. Build normal memakai auth/API.
Default provider lokal fake; tidak ada live calls/deploy otomatis saat setup docs.

## Verifikasi dokumentasi
`python scripts/check_prep.py --workspace` untuk workspace dengan .env privat yang
ignored/untracked; tanpa --workspace untuk paket/CI. Ini memeriksa integritas dan
fixture, bukan aplikasi. Gunakan Python proyek bila python global tidak tersedia.
UAT perangkat, evaluasi provider live, backup/restore dan iOS masih memiliki gate;
lihat STATUS sebelum menyatakan kemampuan atau kesiapan rilis.
