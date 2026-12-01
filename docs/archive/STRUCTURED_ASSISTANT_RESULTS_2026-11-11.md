> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Structured assistant output, 11 November 2026

Selected design: Terstruktur. Scope: new read-only summary, category, projection
and simulation replies show a conclusion, exact comparison/value rows, explanation,
optional next step and collapsed basis/assumptions. Acceptance includes incomplete
data, threshold absence/equality, pre-existing vs new risk, negative/fractional money,
stale snapshots, provider outage, legacy history and narrow/large-text layouts.

## Implementation

- [Backend display builder](../../backend/app/services/assistant_presentation.py)
  uses existing deterministic dashboard/projection snapshots and exact textual
  money formatting. It distinguishes incomplete data, missing thresholds, a balance
  already below the threshold and a newly introduced forecast breach. It preserves
  negative/nonzero fractional money and intermediate calendar month ends.
- [Chat query service](../../backend/app/services/assistant_queries.py) fills optional
  display metadata while retaining the prior textual answer and Dashboard response.
  [Message service](../../backend/app/services/assistant.py) persists it with the
  account-scoped message. Provider-finish revision changes recompute both views;
  failures retain the prepared deterministic result. Provider payloads/prompts,
  privacy notice, routing and ledger/assumption confirmation stay unchanged.
- [Flutter display](../../mobile/lib/features/assistant/structured_reply.dart) validates
  version/shape, renders literal display strings and adapts tables to labeled rows
  for narrow screens, large text or long exact values. It performs no financial
  arithmetic. Assumptions/basis open on demand.
- [Chat screen](../../mobile/lib/features/assistant/assistant_screen.dart) renders one
  structured result, suppressing repeated legacy content/insight. Stale-revision
  warnings precede the values. Missing/unknown/malformed presentation falls back
  to the original readable answer. Existing history is not rewritten.
- [Shared example](../../contracts/examples/assistant-presentation-v1.json) is consumed
  by backend and mobile tests. Metadata is additive; no new endpoint, dependency,
  migration, model or financial policy was introduced.

## Verification

Windows; Flutter3.44.0 / Dart3.12.0; existing backend virtual environment.

From backend, commands use `.venv/Scripts/python.exe`:

- `-m pytest -q`: **308 passed, 75 skipped**, with DB/Redis/Auth Emulator integration
  explicitly skipped. Eight new checks cover exact/shared display results,
  financial boundary cases and provider-outage completion with/without an
  intervening financial revision. The latter uses a fake transaction boundary,
  not a claim of PostgreSQL concurrency or live-provider verification.
- `-m ruff check app/services/assistant_presentation.py app/services/assistant_queries.py app/services/assistant.py tests/test_assistant_presentation.py`: PASS.
- Scoped Ruff format check on those four files: PASS. Final
  `-m pytest tests/test_assistant_presentation.py -q`: **8 passed**.
- `-m app.export_openapi --check`: PASS; runtime contract shape unchanged.

From mobile:

- `flutter test --no-pub`: **143 passed**, including schedule fixes from the prior
  slice. New checks cover display-contract rejection, comparison/basis expansion,
  320px/1.8x text with large negative fractional values, duplicate suppression,
  legacy fallback and read-only behavior. Existing owner switch, confirmation,
  uncertain retry and chat behavior checks remain passing.
- `flutter analyze --no-pub`: No issues found.
- Final `flutter test --no-pub test/assistant_test.dart test/structured_reply_test.dart`:
  **25 passed**, including the assertion that a stale-data warning precedes the
  structured conclusion.
- `flutter test --no-pub tool/capture_assistant_structured.dart`: **1 passed**.
  Actual AssistantScreen rendered with synthetic shared fixture and local Geist/
  Material icon assets. Both collapsed/expanded screenshots visually inspected;
  outputs under `tmp/assistant-structured/` are ignored preview evidence.
- Dart formatting applied to changed assistant files/tests and capture tool.
- Root `python scripts/check_prep.py --workspace` and `git diff --check`: PASS;
  preparation integrity is separate from application testing.

No paid/live calls, deployment, release build, device installation, actual research
data edits or iOS/device acceptance were performed. DB integration was not enabled.
The installed app needs a matching backend rollout and APK rebuild before this
display is visible; older backend/messages continue to use the legacy view.

Next slice: roll out the matching backend and rebuild the Android release, then
verify structured simulation, incomplete-data and stale-history states on a device.
