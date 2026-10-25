# Arsitektur implementasi yang disarankan

## Stack dari sumber
Flutter Android/iOS -> HTTPS -> FastAPI -> PostgreSQL.
FastAPI dan Celery Worker mengimpor AI Orchestrator dari paket Python backend yang
sama; modul ini memanggil OpenRouter. Celery Beat menerbitkan tugas terjadwal ke
Redis, Celery Worker mengerjakannya. FCM untuk push. Railway confirmed by user plan;
Firebase Authentication Google sign-in provides ID tokens verified by FastAPI.
Kotak AI Orchestrator pada diagram adalah batas logika, bukan layanan HTTP baru.
Logo pada diagram tidak menetapkan layanan tambahan seperti Supabase Auth.

## Batas tanggung jawab
| Komponen | Memiliki | Tidak melakukan |
| --- | --- | --- |
| Flutter | Input, transcript review, draft confirmation, UI risk/preferences | Memiliki API key LLM atau menjadi sumber authoritative saldo |
| FastAPI routes | Authentication, validation, DTO dan pemanggilan use case | Arithmetic ledger atau prompt rumit di handler |
| Application services | Konfirmasi/idempotency, perubahan state, transaksi DB | Mempercayai owner/nominal dari model tanpa validasi |
| Domain services | Ledger arithmetic, schedule expansion, projection, alert predicates | Network calls, ORM dependency atau LLM |
| Repositories | Owner-scoped queries, constraints, snapshot revisions | Business policy tersebar dalam query helpers |
| AI Orchestrator | Select relevant context, call adapter, validate structured result | Commit data finansial, membuat aturan saldo, akses DB tak terbatas |
| Celery task | Memuat owner/state terbaru lalu memanggil service bersama | Copy-paste formula atau mengirim push sebelum warning tersimpan |
| PostgreSQL | Ledger, drafts, assumptions, warnings, chats, ownership, outbox | Menyimpan audio aplikasi permanen |
| Redis | Queue/cache sementara, invalidation by owner+revision | Satu-satunya sumber warning atau data finansial |

## Current baseline and remaining target

M0: `backend/app` contains settings, health service, app factory and fake provider
interfaces; Flutter `features/health` has HTTP/mock repositories and status/retry UI.
Synchronous Psycopg/Redis probes execute in FastAPI's sync route thread pool with
short timeouts and connection cleanup. No network clients or schema writes on
module import, no domain schema/auth/worker yet. Stateless probes do not need a
startup connection pool. PostgreSQL migrations start with M1's first domain table.
Flutter uses constructor injection, StatefulWidget/FutureBuilder and Material 3;
no state/router package needed for this single-screen slice.

Remaining target (create only when needed):
`backend/app/api`, `core`, `domain`, `services`, `repositories`, `schemas`,
`integrations/llm`, `integrations/stt`, `integrations/push`, `workers`;
`backend/tests`; `mobile/lib/features/{auth,onboarding,transactions,dashboard,
projections,assistant,warnings,settings}`; `mobile/test`.
Gunakan struktur existing jika repo sudah ada. ORM/migrations, Flutter state dan
HTTP packages ditetapkan di M0 dengan dependency minimal dan lockfile.

## Tiga alur penting
1. AI draft: client Send -> authenticated request -> orchestrator/adaptor -> strict
   schema/business validation -> owner-scoped draft -> user review -> confirm use
   case -> atomic ledger commit + financial revision -> response -> recomputation.
2. What-if: load confirmed snapshot -> deterministic schedule adjustment on copy ->
   scenario response. Tidak ada ledger write atau silent assumption update.
3. Alert: event/task -> current confirmed snapshot -> deterministic predicates ->
   persist/update warning + optional push outbox atomically -> post-commit delivery.
   API menampilkan warning dari DB. Celery retry memakai idempotency; backend
   reconciliation tetap mengecek risiko saat client refresh meskipun worker telat.

## Ketahanan minimum
Unique constraints/transactions untuk confirm, idempotency dan warning episode;
optimistic revision untuk draft assumptions/simulation state; owner-scoped caches;
cache miss/outage harus jatuh ke authoritative data. Fake adapters tersedia dari
awal. Timeout LLM tidak boleh menahan jalur manual. Beat bukan worker; jalankan
satu scheduler per deployment, hindari duplikasi schedule.
Kegagalan DB tidak dapat disamarkan sebagai offline success. Retry tercatat sebagai
pending, bukan completed. Exactly-once push display tidak dapat dijamin FCM;
gunakan stable event_id dan dedup tampilan/dispatch sebisa mungkin.
