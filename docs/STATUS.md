# Status implementasi

Updated: 2026-11-02

## Current
- UI redesign is in progress: shared warm Material theme and four-destination
  navigation, flatter dashboard sections and a Material fix for projection
  expansion panels are implemented. Warning review is a subordinate page with
  Back navigation. Other screens still contain legacy layout and hard-coded styles;
  full redesign and physical-device accessibility acceptance are not complete.
  Current checkout: `flutter analyze` clean; `flutter test --reporter expanded`
  57 passed. A four-tab widget test and updated planning navigation test are included.
- M0-M5 financial core, Firebase ownership/session, exact ledger, confirmed schedules,
  projections/read-only simulation, advisory review/history and deterministic warning
  lifecycle retain their earlier local evidence. No financial arithmetic was moved
  into Flutter/providers; no automatic LLM financial writes were introduced.
- Recovery slice implemented: Flutter compile and missing active-screen controls,
  owner-bound navigation/repositories and shared logout, consent refresh preserving
  pending state, logout before renewed consent, native55s editable voice,
  optional native FCM with persistent secure device binding and token/tap handling.
- M6 feature code now includes explicit OpenRouter/FCM adapter selection (fake
  default), schema/domain validation, exact durable PostgreSQL USD reservation,
  conservative uncertainty and cross-process caps. Live model evaluation remains open.
- M7 feature/packaging code adds participant consent and notice fingerprints,
  self deletion/pending identity cleanup, anti-resurrection tombstones, dry-run
  restore replay and explicit study-completion/DB purge tooling. Shared non-root
  Docker image, Railway role configs, schema checks and signing/build support exist.
- User deferred account/deployment execution while finishing MVP features. Actual
  provider routing/privacy/rates/credentials, reviewed research notice/contact/
  retention, real Google release login, physical Android voice/push/UAT, signed APK,
  hosted CI/Railway, managed backup restore/expiry and iOS remain acceptance gates.
  No actual research-completion date or participant purge was declared/executed.

## Current evidence
- Backend: **194 passed**, real PostgreSQL/Redis plus Firebase Auth Emulator; includes
  a real Celery task. Ruff check and57-file format check PASS; runtime OpenAPI parity
  and fake NLP evaluator N01-N10 PASS. Tests use isolated synthetic schemas; no
  migration was applied to the existing public application schema in this slice.
- Flutter: **56 tests passed**, analysis clean, Android debug APK built. Includes
  transcript edit/explicit Send,55s timer, persistent pending device retry, profile
  logout/self deletion, consent, simulation inputs and old-owner isolation.
- Docker image build and in-image OpenAPI/fake-evaluator checks PASS. Root prep
  integrity, delivery contract and7 preparation safety tests PASS. These are separate
  from live-provider/device/hosted acceptance; no paid provider call was made.
- Exact commands, corrected failures, APK checksum and limitations:
  [MVP_RELEASE_RESULTS](MVP_RELEASE_RESULTS.md). Configuration: [deploy](../deploy/README.md).
  Participant scenarios: [UAT_CHECKLIST](UAT_CHECKLIST.md).
- Earlier evidence remains in [M0_RESULTS](M0_RESULTS.md), [M1_RESULTS](M1_RESULTS.md),
  [M2_RESULTS](M2_RESULTS.md), [M3_RESULTS](M3_RESULTS.md), [M4_RESULTS](M4_RESULTS.md),
  [M5_RESULTS](M5_RESULTS.md), [M6_RESULTS](M6_RESULTS.md) and
  [MERGE_VERIFICATION](MERGE_VERIFICATION.md). Historical absence statements refer
  to their dated checkouts. Local PostgreSQL host port15433 preserves another project.

## Next slice
Configure the reviewed participant environment and live synthetic evaluation, then
signed physical-device acceptance and Railway/backup-restore rehearsal. Apply
migration007 explicitly before using current code against an existing application
schema, with the operator's backup procedure. Do not mark M6 live or M7 participant
readiness complete from local tests. No research-success claim is made.

## Decisions and defaults
D02 Firebase, D03 selected model/US$5/no fallback, D04 Android SpeechRecognizer,
D05 Railway targetUS$5/ceilingUS$10, D07 warning policy, D09 research ownership and
D15 Android delivery/study sequence remain confirmed. D23 records engineering
implementation defaults, including conservative budget reservation and DB purge at
completion+29days; it does not approve provider privacy, live prices or research
material retention. Actual seven-day study follows accepted delivery.
