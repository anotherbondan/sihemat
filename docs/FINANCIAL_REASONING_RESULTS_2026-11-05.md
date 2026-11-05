# Evidence-bound financial explanations — 5 November 2026

User authorized implementation, commit and deployment, including minimum financial
context to configured providers with renewed participant consent.

Projection/purchase/reduction queries collect allowlisted computed evidence:
reference/revision, completeness, balances, safe threshold, breach dates,
unresolved schedules and scenario deltas. Model output selects existing evidence
IDs; backend rejects unknown/duplicate IDs and free-form financial claims.
Original deterministic answers remain present. No financial/warning/push writes.

Provider work runs outside the owner transaction. Completion rechecks owner,
conversation, consent and revision; stale data receives a recomputed backend
answer. No snapshot enters technical logs. Existing routing, bounded fallback and
usage accounting remain. Notice content and fingerprint change together in code,
requiring renewed consent; no variable update or database migration is needed.

Checks from backend using `.venv/Scripts/python.exe`:

- `-m pytest -q`: 299 passed, 75 skipped before final evaluator test addition.
- Focused feature tests: 43 passed; three DB query tests failed in setup because
  PostgreSQL at 127.0.0.1:15432 timed out. Docker engine also unavailable outside
  sandbox. Real DB/emulator acceptance remains unverified.
- `-m app.export_openapi --check`: PASS; public endpoint/message shapes unchanged.
- Final focused checks and deployment evidence are recorded below when completed.

Evaluator scores schema/evidence validity and required-evidence coverage. Fake and
mocked-transport tests do not measure live semantic accuracy, latency or cost.
No unrestricted model-authored advice, calibrated probabilities, or APK rebuild.
Next: physical-device synthetic UAT after renewed consent and measured live-model
evidence-selection evaluation.

Final focused checks: 49 passed, 9 skipped; scoped Ruff PASS. OpenRouter structured-output wire format verified against official documentation: https://openrouter.ai/docs/guides/features/structured-outputs .
