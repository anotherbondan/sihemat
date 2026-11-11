> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# OpenRouter diagnosis, minimal fixes and reviewed fallback

## A. Existing architecture

This is Flutter on Android, not a Compose/MVVM AI client. Kotlin supports native
voice/push; the AI interaction uses a StatefulWidget and a shared repository.

`AssistantScreen.send → act → HttpLedgerRepository.save → package:http →
authenticated HTTPS FastAPI assistant route → AssistantService.send →
OpenRouterLlm.propose → urllib POST /api/v1/chat/completions → JSON/Decimal
parsing → contract/domain validation → owner-scoped advisory storage → response
and history reload → setState → assistant message/draft rendering`.

Firebase ID tokens authenticate the app to HEBAT. The OpenRouter key exists only
on the backend; no shared provider key was added to Android. Model/provider are
explicit backend settings. Requests are non-streaming, use Bearer auth and JSON
role/content messages. Both models still require visible transaction review and
confirmation. The backend route is synchronous FastAPI code; Flutter uses async
Futures. Retrofit, OkHttp, Ktor, Compose, coroutines and ViewModels are not in this
AI path. Android INTERNET permission and HTTPS were already present.

## B. Findings

| Severity / status | File or setting / function | Observed versus expected; evidence |
| --- | --- | --- |
| High, confirmed | OpenRouter account Google ZDR enforcement; adapter provider preferences | HTTP404 body explicitly reported `ZDR violation (account settings)`. Selected AI Studio was excluded before upstream generation. Request `zdr:false` cannot override account enforcement. User screenshot showed Google toggle ON; user changed it. After the effective change, the same pinned model/provider returned HTTP200 for plain text. |
| High, confirmed | `draft_validation.draft_schema`, `OpenRouterLlm._propose` | Sending the full application schema produced HTTP400 with an upstream compiler error about too many constraint states. Provider schema should be supported without weakening authoritative backend checks. |
| High, confirmed | Provider schema constants/enums | After reducing constraint complexity, HTTP200 output was rejected for `schema_version`, then `items[0].essentiality`. Schema fields lacked explicit provider-side types. Typed enums and nullable unions produced a draft passing both unchanged contract and domain validation. |
| High, confirmed | `AssistantService.send` and `validate_schema` | Live `Proposal` inherits dict to attach metadata; the service passed it unchanged into a validator requiring exact `dict` type. A correct live response was rejected during the service's second validation. Plain fake dictionaries hid this boundary issue. Added a real-adapter/stub-HTTP/real-DB regression that would fail before normalization. |
| Medium, confirmed | `post_json`, `OpenRouterLlm.propose`, assistant exception handling | HTTP, network and parsing exceptions were collapsed into one unavailable message. Now only static failure categories/statuses cross the boundary; raw bodies and exception text are not logged/returned. |
| Medium, confirmed transient observation | Selected provider availability | Controlled synthetic requests also received HTTP429. This is separate from schema/privacy failures; no fabricated outage cause is asserted. User later explicitly selected a bounded DeepSeek fallback. |
| Medium, addressed for new fallback | Flutter repository timeout |12s was insufficient for two serial provider attempts capped at10s each plus backend overhead. Only assistant-message POSTs now have25s; other requests retain12s. |
| Suspected/remaining | Future.timeout cancellation | Flutter timeout does not itself cancel backend work. Existing idempotency, unknown-result retry and explicit financial confirmation contain duplicate-write risk. No evidence this caused the observed provider failures; lifecycle architecture was preserved. |

## C. Root cause

The failures were layered: account privacy filtering prevented generation;
after it was corrected, Gemini rejected the full constraint schema; after the
provider representation was corrected, the live metadata wrapper still failed
service validation. HTTP status alone was never treated as proof. Plain-text,
structured-adapter and complete-service tests isolated these boundaries.

Primary remains `google/gemini-2.5-flash-lite` through `google-ai-studio`. Public
endpoint metadata confirmed availability and structured-output support. A local
read-only key probe returned HTTP200 with usage0/remaining key limitUSD5 at the
start; this was not an account-wide credit or permanent balance claim.

## D. Implemented changes

- `backend/app/integrations/draft_validation.py`: build a separate provider
  structural schema. Keep required fields, object shape, typed constants/enums
  and nullable unions. Exclude string/array bounds, regex, date format and unique
  constraints from provider decoding; the original contract and all local checks
  remain intact, including positive exact money, dates, item limits and questions.
- `backend/app/integrations/live_providers.py`: bounded error-body inspection
  classifies known privacy/schema rejections without retaining text; separates
  HTTP/network/timeout/response/usage errors. Adds one optional model fallback,
  never same-model retries or uncontrolled provider failover.
- `backend/app/services/assistant.py`: validate `dict(proposal)` while retaining
  wrapper metadata. Preserve safe failure metadata and show actionable Indonesian
  failure messages. Financial confirmation remains separate.
- Settings/account notice and Railway authoring: explicitly reviewed fallback
  route `deepseek/deepseek-v4-flash` / `deepinfra/fp8` / response `DeepInfra`.
  Require ZDR/no-training filters, disable reasoning, validate the actual route,
  and keep separate durable usage records for each attempt. Enabling it changes
  the notice fingerprint and discloses DeepInfra; the user visibly accepted the
  new notice in the installed app. Budget blocking remains removed as requested.
- Fallback only for timeout, explicitly unavailable endpoints and
  HTTP408/429/500/502/503/504/529. No fallback on credentials, credit, privacy,
  policy, schema or output validation failures. At most two total attempts.
- Flutter repository/tests: dedicated25s assistant timeout. Signed Android version
  `0.1.2+3`, existing signer preserved, in-place install; no UI redesign or new
  dependency. No new ledger/API schema migration.

## E. Verification results

Executed automated checks:

- Ruff lint and formatting checks PASS for changed Python code.
- Final backend full non-integration run:195 PASS;71 integration/emulator tests
  skipped by explicit flags. These are not a sum of independent scenarios.
- Targeted real PostgreSQL run:87 PASS on the final wrapper-fix implementation,
  including adapter/service/DB, error UX, ownership, idempotency, fallback and notice
  acceptance. Existing containers/volumes were preserved, with isolated test schemas.
- Flutter analysis: no issues. Flutter tests:86 PASS. Railway TypeScript check
  and topology test PASS.
- Preparation integrity check `scripts/check_prep.py --workspace` PASS; its7
  safety tests PASS. Updated its obsolete blanket fallback prohibition to require
  an empty fallback model and review=false in the example environment, preserving
  fake defaults and explicit opt-in. This check does not test an application.
- Controlled local text test: HTTP200, nonempty content, exact primary route,
  finish reason stop, reported costUSD0.0000009.
- Controlled full primary draft: HTTP200, full original contract/domain PASS,
  one item, reported costUSD0.0000853.
- Pinned DeepSeek/DeepInfra ZDR draft: HTTP200, original validation PASS, one item,
  reported costUSD0.00004464.
- Injected primary503 followed by a real DeepSeek call: PASS, exactly two
  attempted model IDs, fallback_used true, actual route/validation PASS, reported
  costUSD0.00002952. Primary failure was synthetic, not a real outage claim.
- HTTP400/401/402/403/404/408/422/429/500/502/503/529, network errors, timeouts,
  malformed/empty-shaped responses, metadata safety and no blind retry tested
  without external calls. Earlier live429s were not marked successful.
- APK built using public production config and existing signing material.
  Signature and package/version checks PASS. SHA-256
  `331fe4e0ddaa526c232b037738d35d3bbb8e6fd3397c8e8becb9d4bbd6e5e4a7`.
  Artifact `build/releases/hebat-0.1.2-20261103.apk`, adjacent checksum file.
  Archive/config checks PASS; no private signing/Admin/environment files found;
  packaged app libraries contain the production API origin. `adb install -r`
  succeeded, version3 verified, no uninstall/data reset.

Diagnostic scripts used only synthetic requests and safe metadata under ignored
`tmp/`; no production verbose/body/stack logging was introduced. The standard
release PS1 was refused by local execution policy, so equivalent individual
pub-lock/analyze/test/build commands were executed instead. No policy was changed.

### Physical device result

At 11:02:08 WIB a synthetic explicit-date meal expense was sent once using the
installed APK0.1.2+3 against the final API. A fresh UI inspection showed the
editable review form with amountRp20,000, expense direction and date2026-11-03;
the card explicitly said it was awaiting review/confirmation. Inferred category/
classification remained visible and editable. This establishes actual
APK → authenticated backend → live adapter → complete validation → draft storage
→ UI rendering success. The agent did not review/confirm it as a ledger write.
Earlier failed messages remain in history; they do not indicate failure of this
last successful request. No synthetic chat or existing account data was deleted.

### Deployment evidence

Final API `7a6506ab-112c-4bf5-9fc4-b5a310748cfb` SUCCESS; HTTPS health/dependency/auth
smoke PASS. Startup schema application is a no-op; no migrations changed.
Final Python/SQL upload manifest SHA-256:
`adcd89b4a44f78d94c72b165e6e06f6b385920482d8b4ba9aa39583d184200dd` (46 files).
Before replacing Beat, its old deployment was stopped and REMOVED verified.
Fallback variables were explicitly staged on API/worker/Beat with
`railway variable set ... --skip-deploys`; no credentials or notice text were
exported or replaced. The notice supplement is derived from the enabled model
and covered by its fingerprint. Final worker `7d1f906c-2a12-4298-b293-02ddb275ab69`
and Beat `0c66bf86-96c5-4512-81fc-dab4af538a34` SUCCESS. Final project readback:
all five services SUCCESS, one RUNNING instance per latest deployment; final
hosted smoke PASS. Intermediate diagnostic deploys are retained in private Railway metadata;
only final behavior is claimed here.

## F. Remaining risks

- Model output still needs correction/review; these synthetic checks do not
  establish general Indonesian NLP accuracy or research success.
- Both models use the same OpenRouter account, so account/network/credit failures
  can affect both. Per-provider filters and notice agreement must remain current.
- Direct Railway SSH remains unavailable on port22; earlier managed-backup
  creation was refused because it requires Pro. No new migration/data reset or
  managed restore was performed, and no backup protection is claimed.
- Latest prices/retention were checked at integration time, not guaranteed
  permanently. Fallback token rates observed at the pinned endpoint were
  USD0.09/0.18 per million input/output tokens; actual costs remain recorded.
- Physical airplane-mode/TLS failure/cancellation stress testing was not performed;
  controlled unit/widget failures cover these states only at their tested boundary.
  iOS, full study UAT and production readiness are not inferred.

See [official references](../SOURCES.md) and the earlier
[budget removal rollout](BUDGET_BLOCKING_REMOVAL_2026-11-03.md) for separate history.
