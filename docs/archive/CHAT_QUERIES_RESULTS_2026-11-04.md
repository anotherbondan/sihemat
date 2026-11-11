> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Assistant appendix queries — 4 November 2026

Scope: connect the appendix financial questions to the existing authenticated
assistant conversation, using shared deterministic calculations. No deployment,
paid/provider calls, real-account writes, signing, APK build or device UAT.

## Behavior and files

- `backend/app/services/assistant_queries.py`: bounded Indonesian intent routing,
  exact IDR validation, current-month summary and ranked expense categories,
  conditional month-end/explicit-horizon forecast explanations, purchase and
  selected monthly-expense reductions. Missing date/source/horizon and ambiguous
  amounts ask for complete restatement. No schedule/date is silently invented.
- `assistant.py`: compute and store replies under the existing verified-owner lock
  and one as_of, sharing owner-filtered ledger/planning reads. Query answers bypass
  the LLM entirely. Existing history, receipts, deletion and transaction review/
  confirmation remain; only conversation/advisory receipts are written by queries.
- `assistant_models.py` and `contracts/openapi-runtime-v0.2.json`: additive auto
  message intent/default; explicit transaction/insight compatibility retained.
  `/transaction-drafts` still forces the transaction contract. No migration.
- `planning_domain.py`: optional internal through endpoint, constrained within the
  requested horizon; month-end forecasts require only the actual requested coverage.
  Existing monetary arithmetic/partial-realization and calendar rules are reused.
- Flutter assistant sends auto on explicit Send, offers transaction/question copy,
  renders persisted reply content and flags old answers after financial revision
  changes. Typing, voice transcript and keyboard Enter cannot auto-send.
- Backend query tests and Flutter assistant/release tests cover these boundaries.
  API and DECISIONS document the limits and engineering defaults.

## Acceptance evidence

Commands are from backend or mobile respectively, using locked dependencies.

| Check | Command/environment | Result |
| --- | --- | --- |
| Backend complete non-integration suite | `uv run --frozen pytest -q` | 236 PASS; 74 integration/emulator skips (not claimed tested by this run) |
| Query suite including actual PostgreSQL | `uv run --frozen pytest tests/test_assistant_queries.py --run-integration -q`; APP_ENV=test, AUTH_MODE=disabled; dedicated PostgreSQL18 at127.0.0.1:15434 | 31 PASS, no skips; 29 pure/contract cases and2 service/API/database tests |
| Flutter complete suite | `flutter test --no-pub --reporter compact` | 127 PASS |
| Flutter focused assistant/voice/release | `flutter test --no-pub test/assistant_test.dart test/release_features_test.dart test/voice_input_test.dart` | 28 PASS (subset, not additional unique tests) |
| Flutter analysis | `flutter analyze --no-pub` with Flutter3.44.0 / Dart3.12.0 | No issues |
| Python scoped lint/format | `uv run --frozen ruff check` and `ruff format --check` on assistant.py, assistant_models.py, assistant_queries.py, planning_domain.py and test_assistant_queries.py | PASS |
| Dart format | `dart format` on assistant screen and assistant/release tests | Clean |
| Runtime contract | `uv run --frozen python -m app.export_openapi --check` | PASS |

The database tests use randomly named disposable schemas, synthetic accounts and
an isolated temporary PostgreSQL cluster under ignored tmp/chat-query-pg. Existing
native services, application schemas and Docker volumes were not reset. Docker
Desktop engine inventory did not respond; a separate native test cluster was used.
The test cluster is stopped after verification.

An initial combined assistant/planning/warning run had66 PASS and1 failed new test:
the test named the existing push_outbox table incorrectly as notification_outbox.
That fixture was corrected; the final query suite above passes. Do not report the
initial combined run as all passing. Early intent recognition also exposed the
Indonesian mengurangi spelling; it was corrected and the final routing cases pass.

Actual DB/API assertions include account isolation, no cross-owner financial figures,
idempotent replay, changed-body conflict, stale revision conflict, fresh balances
after a later confirmed transaction and retained historical answer basis. A fully
confirmed monthly schedule scenario increases the final balance by Rp600000 over
three occurrences; before/after profile, ledger, schedule/version, planning,
allocation/resolution, warning episode and push outbox rows are identical.

## Limits and next slice

This is bounded language support with deterministic reply templates, not a general
conversational planner or evidence of LLM/NLP accuracy. Purchase needs a future
besok/ISO date; monthly reduction needs an explicitly named monthly schedule and
supported horizon. Bare follow-up replies are not resolved against prior messages;
the clarification explicitly asks for the complete question again. Current-month
summary/category queries use current confirmed data; other report dates retain
existing date controls. Missing coverage/threshold never claims unconditional safety.

The installed APK and Railway API are unchanged by this slice. Next: build the
updated signed Android artifact and deploy the matching backend under release
authorization, then rehearse all8 appendix scenarios on a physical device,
including notifications denied and revoked. Full participant UAT, managed backup
acceptance, iOS and seven-day research remain separate; no success is inferred.
