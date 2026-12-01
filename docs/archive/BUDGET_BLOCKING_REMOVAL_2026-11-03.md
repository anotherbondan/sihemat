> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Remove runtime LLM budget blocking — 3 November 2026

Later same-day resolution: [provider diagnosis and fallback](OPENROUTER_DIAGNOSIS_2026-11-03.md)
isolated privacy/schema/response-wrapper failures and verified a live draft on
APK0.1.2+3. Failures below describe the earlier budget-removal-only rollout.

User instruction: `hapus mekanisme budget blocking` supersedes earlier application
budget-cap decisions. The subsequent explicit `deploy` instruction authorized
the Railway rollout recorded below. Live draft success remains unverified/failed.

## Behavior

- Lifetime, owner-daily and request spending limits no longer gate live calls.
  Live settings no longer require caps or compare full-context estimates to them.
  Legacy cap variables remain accepted for rolling compatibility but are ignored.
- The legacy database disabled flag, retired spending and uncertain reservations
  cannot prevent another call. No historical records are cleared or reset.
- Exact PostgreSQL usage accounting remains. Settlements above estimates are
  recorded without disabling new calls. Deleted-owner checks and settlement
  idempotency remain enforced.
- OpenRouter requests no longer carry `provider.max_price`. Explicit provider,
  model, privacy, schema validation, timeout and output-token controls remain;
  there is no automatic retry/fallback. OpenRouter's own credit/key limits apply.
- No public API or database migration changes. Operator `app.maintenance budget`
  now returns `spent_usd`, `reserved_usd`, `budget_blocking: false` instead of
  `cap_usd`. Legacy in-process CostGuard is unused by the runtime and remains a
  historical readiness/test helper; it is not wired into live requests.

## Verification actually run

From `backend`:

- `.venv/Scripts/ruff.exe check app tests`: PASS.
- `.venv/Scripts/ruff.exe format --check app/core/settings.py app/integrations/durable_budget.py app/integrations/live_providers.py app/evaluation/llm_eval.py tests/test_release_features.py`:
  PASS, five files formatted.
- `.venv/Scripts/python.exe -m pytest -q`: 148 PASS, 63 integration/emulator
  tests skipped by their explicit flags.
- With task-local `POSTGRES_PORT=15433`, `.venv/Scripts/python.exe -m pytest tests/test_release_features.py --run-integration -q`:
  22 PASS, real PostgreSQL. Existing Docker DB/Redis containers were started with
  original volumes preserved. No hosted database used.

From `.railway`: `npm.cmd run check` PASS; `npm.cmd test` PASS (one topology test).
`git diff --check` PASS.

Regression coverage includes concurrent usage recording beyond all historical
caps, old disabled/retired state, uncertain estimates after restart, exact
above-estimate settlement, a successful stubbed provider call through the real
DB recorder, deleted-owner rejection, account purge, privacy and no-fallback
failure cases. No paid calls were made.

## Handoff

Source changes are in settings, durable accounting, live provider payload,
provider tests and Railway configuration. No APK change is required for this
backend behavior. The connectivity failure's exact cause remains unverified;
removing the budget gate did not restore valid draft responses in the retest.

## Authorized Railway rollout

All commands target the existing production environment in project `hebat-uat`.
No schema/contract/lockfile changes were included. Uploaded Python/SQL manifest:
SHA-256 `5a138ae7ee1a963dea022244e79fe13f0b06879c12fb720d3bb3d34ade3d9c17`
(46 files; digest includes relative paths and bytes).

1. Saved prior deployment metadata privately under ignored `tmp/` for rollback.
2. `railway postgres pitr backup create --service postgres --environment production --name pre-budget-block-removal-20261103 --json`
   was refused: manual backups require Pro. No plan upgrade or backup was made.
   Proceeded with this code-only, unchanged-schema rollout; no restore rehearsal
   or backup protection is claimed. This is an operational limitation.
3. `railway down --service beat --environment production --yes`: previous Beat
   `062349cc-e9a3-429b-b17a-3de82b1babdf` verified REMOVED before its replacement.
4. `railway up --service api --environment production --detach --message ... --json`:
   `1f534d44-b478-4587-928f-54b005dc75e7`, SUCCESS. Startup logs show migrations
   `Applied: none (already current)` and application startup complete. Previous
   compatible API deployment: `32ca551a-7348-4b18-88f4-61f39216f160`.
5. Same upload command for worker, then Beat after worker success:
   worker `2dd88991-6381-4b94-8e8f-f19643408a17`, SUCCESS;
   Beat `1a94c465-adcd-494a-9c32-efe8a2f754e2`, SUCCESS.
6. Final `railway status --json`: API/worker/Beat/PostgreSQL/Redis all SUCCESS,
   each latest deployment has one RUNNING instance. Worker and Beat startup logs
   show their expected Celery role and private Redis broker. This is not a new
   task-delivery or warning-policy acceptance test.
7. Hosted smoke script PASS before rollout, after API, and after all services:
   liveness/readiness/dependencies and unauthenticated profile/ledger checks.

No IaC apply or secret mutation was needed. Existing cap environment variables
remain on Railway but are ignored by the new code; the authoring configuration
no longer introduces them. No database records/reservations were reset.

## Physical APK retest after deployment

After reconnecting/unlocking the existing USB device, opened HEBAT and a new
synthetic conversation. At 09:53:36 WIB sent `Hari ini beli makan Rp20.000`
once using the transaction composer. The application displayed the submitted
text and the same `Draft sementara tidak tersedia` response. No confirmation,
ledger write, automatic retry, reinstallation or data deletion was performed.

Thus deployment and hosted health checks PASS; live valid draft flow FAIL.
Provider contact/billing and the precise error remain unverified. Do not claim
that budget blocking was the original cause. Next slice: safe failure-category
diagnostics for transport/HTTP/output validation and inspect provider activity,
without logging raw chats, tokens or provider exception bodies.
