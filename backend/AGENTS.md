# Backend scope
Read root AGENTS plus financial rules/API/security before relevant work.
Target FastAPI modular monolith shared with Celery. M0 health, M1 auth/profile and
M2 manual ledger/dashboard exist; Celery and later planning/assistant/warning slices exist. Read STATUS for evidence.

- Keep routes thin, domain arithmetic pure, services transactional, adapters
  replaceable. One unit-of-work/session per request/task; no shared mutable ORM
  session across concurrent requests. Pick a consistent sync/async DB strategy.
- Confirmations and explicit user writes only. Validate provider outputs with
  schema+domain checks. Missing fields never default to invented financial facts.
- Transaction ownership belongs in repository queries and mutation constraints.
  Recheck ownership and revision when queued tasks execute, not just enqueue.
- Decimal money, UTC storage, owner timezone calendar. No float JSON encoding.
- Use migrations, constraints and idempotency, not create_all on production boot.
- Fake LLM/STT/FCM adapters by default; no live calls during automated tests.
- Celery wrappers call the same services; retries do not duplicate ledger/outbox.
  Persist warning before push. Domain alerts must work without LLM responses.
- Cache keys include owner+scope+revision and are invalidated after commit.
- Use request metadata logs without raw transcripts/transactions/secrets.
- Use installed pytest/Ruff and locked dependencies. Document the actual
  working test/lint/migration commands in QUALITY and STATUS; device/live acceptance is separate from installed application checks.
- Tests prioritize calculation edge cases, unauthorized access, state transitions,
  duplicate/concurrent confirms, provider failures, revoked permission and purge
  resurrection. Use real PostgreSQL integration checks for DB constraints; SQLite
  or mocked repositories cannot establish PostgreSQL concurrency correctness.
