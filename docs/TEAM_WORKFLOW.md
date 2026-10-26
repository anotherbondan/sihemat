# Two-developer delivery workflow

Deadline: **31 October 2026, 23:59 WIB (Asia/Jakarta)** for the full documented MVP,
signed Android APK and working Railway backend. Seven-day study starts only after
release acceptance. iOS verification follows separately. Schedule is a target;
failed checks remain incomplete, including at the deadline.

Backend developer (full time) owns FastAPI, PostgreSQL/migrations, deterministic
services, Firebase verification, adapters, Redis/Celery, Railway, contracts and
backend tests. Flutter developer (full time) owns UX, Flutter, mock/HTTP clients,
Google sign-in, Android voice/permissions/push, widget tests, signing/device tests.
Research owner is the user, supported by backend; no raw app-data research exports.
User provisions service/billing access and pilot Google identities on 26 October
and reviews consent/provider disclosures. Missing credentials leave fake adapters
enabled; they do not excuse a participant-readiness claim.

## Daily task board (targets; measured local evidence linked separately)

| Date | Backend | Flutter | Shared acceptance |
| --- | --- | --- | --- |
| 26 Oct | Setup refresh, API/DB baseline, Firebase verification, Railway baseline | UX, Android scaffold, repositories/navigation, login/signing | Signed test APK -> deployed health/profile |
| 27 Oct | Opening anchor, manual ledger/idempotency/edit/delete/dashboard; R02 partial | Opening review, forms/list/edit, dashboard/retry | Two isolated accounts -> correct dashboard; M2 evidence in M2_RESULTS |
| 28 Oct | Confirmed schedules, forecast, allocations, assumption confirm, read-only simulation, predicates | Schedules, horizons, assumptions, what-if, warnings | M4 local evidence: M4_RESULTS; reference arithmetic and unchanged scenario baseline. Warning preferences remain M5 |
| 29 Oct | AI drafts/correction/confirm, history, STT, usage reservations | Assistant, review, transcript -> Send -> confirm | M3 fake local evidence: M3_RESULTS; voice/live provider M6 pending; manual outage fallback |
| 30 Oct | Beat/worker, episodes/outbox/FCM, deletion, restore, costs | Push lifecycle, switching/deletion, accessibility/device failures | Signed build full UAT on Railway |
| 31 Oct | Fixes, concurrency/isolation, restore/purge evidence, release | Regression, final signing/APK, installation instructions | All release evidence and limitations recorded |

Daily 17:00–18:00 WIB: integrate a real backend-to-device flow, review failures,
write exact evidence and next-day handoff. Record blockers as owner/action/needed-by;
keep independent fake/mock work moving. Prioritize remaining requirements, never
silently remove them to make the deadline. Use [IMPLEMENTATION_PLAN](IMPLEMENTATION_PLAN.md)
for milestone acceptance, [QUALITY](QUALITY.md) for release gates.

## Contract and branch handoff

Before each feature: backend proposes request/response DTOs, auth, errors,
revision/idempotency and synthetic examples; Flutter reviews before coding.
Version OpenAPI and fixtures under contracts. Design contract is distinct from
runtime-generated schema; compare them once routes exist. Breaking DTO changes
require both developers' review and paired updates to mocks/HTTP mapping/tests.
Mock repositories return fixed fixtures through identical DTOs/interfaces; they
contain no alternative financial engine. Mock mode must be explicit in developer
builds and fail closed for participant releases.

Use short-lived feature branches from the integration branch. Backend/mobile file
ownership avoids collisions; both review shared contracts and each other's changes
before merge. No automatic commits or merges by agents. Each handoff lists task/R
IDs, changed behavior/files, contract version, exact checks/results, blockers and
one next slice. Preserve unrelated changes. Blocking review rules are in AGENTS.md.

Task status values: planned, in progress, blocked, verified. Move to verified only
with a reproducible command/device result, tested commit and evidence location;
document completion does not advance application status.
