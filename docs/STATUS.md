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
- Railway is deployed: **https://api-production-fc736.up.railway.app**.
  API/worker/one Beat/PostgreSQL/Redis are SUCCESS in the dedicated
  [hebat-uat](https://railway.com/project/26b88864-de1b-4c20-920d-4e9404714282)
  project in Singapore. Admin JSON is sealed, Firebase project/UID access and the
  owner's confirmed Rasyad contact/30-day material retention are configured.
  All7 migrations, HTTPS smoke, runtime schema contract and Firebase reads pass;
  worker responds and receives scheduled ticks. Local API URL/client config updated.
  FCM is now live and a synthetic data-only push reached the physical Android
  debug client; tapping it opened Peringatan. Gemini is configured live with the
  owner's approved55-day provider retention and renewed consent, but paid model
  evaluation awaits OpenRouter credit (last observed zero; user deferred funding).
  Hosting baseline: [RAILWAY_RESULTS](RAILWAY_RESULTS.md).
- UAT account access fixed: all verified Google accounts are now permitted through
  explicit wildcard membership; Firebase verification/consent/owner isolation stay
  required. The user confirmed that the previously failing second account can load
  the notice and proceed using the old APK. [Access fix](UAT_ACCESS_RESULTS.md).
- Signed release APK `0.1.1+2` built and verified,50.5MiB; actual release certificate
  SHA-1/SHA-256 are registered in Firebase. Calendar/time inputs use fixed WIB,
  whole rupiah inputs work, and the restored onboarding form reached review on HP
  without confirming financial writes. [Android release evidence](ANDROID_RELEASE_RESULTS.md).
- Actual
  live model evaluation, real Google release login, physical Android voice/full UAT,
  hosted CI, managed backup restore/expiry and iOS remain acceptance gates.
  No actual research-completion date or participant purge was declared/executed.

## Current evidence
- Backend: **205 passed**, real PostgreSQL/Redis plus Firebase Auth Emulator; includes
  a real Celery task. Ruff check and59-file format check PASS; runtime OpenAPI parity
  and fake NLP evaluator N01-N10 PASS. Tests use isolated synthetic schemas; no
  migration was applied to the existing public application schema in this slice.
- Flutter: **69 tests passed**, analysis clean, signed Android release APK built.
  Access-fix regression subset: **56 backend tests passed** with real PostgreSQL;
  updated artifact/checksum and user acceptance: [UAT_ACCESS_RESULTS](UAT_ACCESS_RESULTS.md).
  Current commands/signature/checksum and device limits are in
  [ANDROID_RELEASE_RESULTS](ANDROID_RELEASE_RESULTS.md). Includes
  transcript edit/explicit Send,55s timer, persistent pending device retry, profile
  logout/self deletion, consent, simulation inputs and old-owner isolation.
- Docker image build and in-image OpenAPI/fake-evaluator checks PASS. Root prep
  integrity, delivery contract and7 preparation safety tests PASS. These are separate
  from live-provider/device/hosted acceptance; no paid provider call was made.
- Exact commands, corrected failures, APK checksum and limitations:
  [MVP_RELEASE_RESULTS](MVP_RELEASE_RESULTS.md). Configuration: [deploy](../deploy/README.md).
  Participant scenarios: [UAT_CHECKLIST](UAT_CHECKLIST.md).
- Railway slice:205 backend tests PASS with real PostgreSQL/Redis/Auth Emulator,
  Ruff/59-file format PASS, IaC typecheck/graph test PASS,12 offline tooling tests
  PASS, Docker build and in-image OpenAPI/fake evaluator PASS. Hosted checks now
  additionally verify PostgreSQL18.6/Redis8.2.11,7 migrations, API UID10001, one
  worker,5 scheduler ticks and no backlog/errors at inspection. This does not prove
  signed Google login, actual warning/push delivery or physical-device acceptance.
- Earlier evidence remains in [M0_RESULTS](M0_RESULTS.md), [M1_RESULTS](M1_RESULTS.md),
  [M2_RESULTS](M2_RESULTS.md), [M3_RESULTS](M3_RESULTS.md), [M4_RESULTS](M4_RESULTS.md),
  [M5_RESULTS](M5_RESULTS.md), [M6_RESULTS](M6_RESULTS.md) and
  [MERGE_VERIFICATION](MERGE_VERIFICATION.md). Historical absence statements refer
  to their dated checkouts. Local PostgreSQL host port15433 preserves another project.

## Next slice
Install/test the signed Android client against the hosted API, verify release
Google login and physical-device/two-owner UAT, then complete reviewed live-provider
synthetic evaluation and managed backup restore/expiry rehearsal. Cloud schema is
current; apply007 explicitly only before using current code against an older local
application schema. M6 live/M7 participant acceptance are not complete from hosting
and unit tests alone. No research-completion date or research-success claim is made.

## Decisions and defaults
D02 Firebase, D03 selected model/US$5/no fallback, D04 Android SpeechRecognizer,
D05 Railway targetUS$5/ceilingUS$10, D07 warning policy, D09 research ownership and
D15 Android delivery/study sequence remain confirmed. D23 records engineering
implementation defaults, including conservative budget reservation and DB purge at
completion+29days; it does not approve provider privacy or live prices. The owner
separately confirmed research-material retention on2 Nov. Actual seven-day study
follows accepted delivery.
