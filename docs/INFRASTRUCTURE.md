# Infrastruktur

Bersumber dari konfigurasi repo dan bukti historis; bukan pemeriksaan layanan live.

| Lingkungan | Komponen dan sumber |
| --- | --- |
| Lokal | compose.yaml: PostgreSQL/Redis saja; API/worker/Beat dijalankan terpisah |
| Railway | API, worker, satu Beat, PostgreSQL/Redis; .railway/railway.ts dan backend/app/launch.py |
| Android | Flutter → HTTPS API; Firebase Google auth; optional FCM; tanpa backend/provider key |

Compose mem-pin digest PostgreSQL 17 dan Redis 7.4. Loopback POSTGRES_PORT default
15432 → 5432; REDIS_PORT default 6379. Bukti lokal memakai override 15433 ketika
15432 dipakai proyek lain. Selaraskan API/checks tanpa menghapus volume.
PostgreSQL authoritative dan menyimpan outbox; Redis queue sementara. API/worker
berbagi services deterministik; Beat menjadwalkan saja. Satu Beat saat rollout.

Inventaris konfigurasi: .env.example; nilai rahasia tetap privat di environment.
Adapter lokal default fake. Jangan menyalin .env ke dokumentasi. Setup aktual:
[backend](../backend/README.md), [mobile](../mobile/README.md). Prosedur migrasi,
rollout dan rollback: [deploy](../deploy/README.md), [RUNBOOK](RUNBOOK.md).
Backup/restore dan iOS acceptance masih gate terbuka sesuai STATUS. Jangan
menjalankan deployment hanya untuk memperbarui dokumen ini.
