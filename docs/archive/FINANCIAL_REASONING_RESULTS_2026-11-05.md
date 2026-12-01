> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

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

## Rollout

Application commit `14e8a95` uploaded from the unchanged repository checkout to
existing hebat-uat production using Railway CLI. No Git push, IaC apply, variable
change, database reset, paid provider evaluation or APK build.

| Service | Deployment | Verified state |
| --- | --- | --- |
| api | 01d0eb86-1b3d-4930-8d23-6bc40f9d1bed | SUCCESS / 1 RUNNING |
| worker | af28be65-913b-4596-afd9-c4391960528e | SUCCESS / 1 RUNNING |
| beat | 05d103ed-c81d-4c3e-ad7a-68058d20f7b8 | SUCCESS / 1 RUNNING |

Deployed API, then worker, stopped old Beat and verified no active deployment,
then uploaded replacement Beat. Final status confirms one instance per service.
PostgreSQL/Redis deployment IDs unchanged. API startup: migrations already current,
application startup complete. Beat configuration/schema check passed.

`backend/.venv/Scripts/python.exe scripts/smoke_deployment.py --base-url
https://api-production-fc736.up.railway.app`: PASS liveness, readiness, profile auth,
ledger auth. Hosted `/openapi.json` compared exactly with versioned runtime
contract: PASS. `git diff --check`: PASS (line-ending normalization notice only).
No physical-device or renewed-consent participant test was run. No new managed
backup/restore protection is claimed; existing operational limitation remains.
