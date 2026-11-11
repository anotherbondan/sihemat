> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# M3 local advisory text and assistant history evidence

Measured26 October2026 on Windows, after M4 commit59cc1dc. This is the fake-adapter
vertical slice. No paid model/STT call, new provider SDK, deployment, live Google
acceptance, participant readiness or research outcome is claimed.

## Scope and acceptance

R04 text -> draft -> correction -> review -> explicit confirmation; R06 user-reviewed
category/source/mandatory-flexible metadata; R14 owner-scoped history/deletion;
backend dashboard insight portion of R07 and local metadata portion of R16.
The10 fixed fake examples are fixtures, not measured Indonesian NLP accuracy.
General extraction/model evaluation and D03 live routing/privacy/budget remain M6.

Migration004 adds conversation tombstones, scoped messages, versioned draft rows and
nullable confirmed source/essentiality columns. Migrations001-003 are unchanged.
Runtime OpenAPI and shared contracts/examples/assistant-v0.1.json describe the typed
provider/runtime objects; backend and Flutter consume the same synthetic examples.
No dependency or lockfile changed.

Extraction validates the advisory schema and domain rules: required/null fields,
exact positive string money, dates, bounded items/questions, inferred fields and
status consistency. It has no ledger/assumption/threshold/push access. Each item is
a separate draft. Unknown values remain null, including transfer direction and
negative/refund ambiguity. Malformed provider output/errors create an unavailable
assistant reply and preserve manual entry. Fake extraction only recognizes the10
specified strings; other text asks for clarification. No general parser is claimed.

Draft reference time, timezone, base financial revision, version, expiry and review
flag are server-owned. Date-only effective times are visible proposals (12:00 local
for earlier dates; reference time for today). Same-local-opening dates, past cutoff,
missing and future dates require clarification. The unchanged proposed clock keeps
date_proposal provenance after review; an explicitly changed timestamp becomes
user_timestamp.30-minute expiry is an engineering default. PATCH can save partial
corrections or explicitly rebase stale drafts, without changing the ledger revision.

Confirm is a separate endpoint/action requiring the current draft version, financial
revision, completed fields, effective timestamp and recorded user review. It composes
the M2/M4 ledger command in the same PostgreSQL transaction/profile lock as the
unique draft->transaction link. Confirmed source/classification, receipt, revision
and ledger row roll back together on failure. Concurrent same-key confirms replay
once; another key cannot confirm the same draft again. Confirming one extracted
item makes other items stale until reviewed against the newer revision.

Advisory receipts retain request hashes and opaque resource references only. A retry
resolves current owner-visible history; deleted content cannot replay. Financial
confirmation receipts retain exact original results, even after deletion. Omitted
allocations/source/essentiality still hash as older M2/M4 requests; the legacy mutation
response shape remains unchanged. Explicit null metadata clears it; omission on
transaction PATCH preserves it. Detail reads and optional Flutter manual controls
show/correct confirmed source/classification without hidden model authority.

Provider calls run outside DB locks. Completion reacquires the owner lock and checks
the active conversation before any result insert. A duplicate in-flight request
returns processing history without a second provider call. Deletion removes messages
and ALL sourced draft payloads, including confirmed historical drafts, and keeps a
minimal tombstone. It does not remove or revert confirmed transactions/metadata.
Delayed completion cannot resurrect history. Backup/account purge enforcement is M7.

Insight bypasses provider calculation and reads the deterministic dashboard from a
fresh locked snapshot, with as_of/revision/timezone stored on the message. New ledger
state always outranks old chat; Flutter labels old snapshots as historical. Only
current text and minimal server date context enter the fake provider, without owner
identity or full history. Provider metadata records fake model, prompt/schema/rule
versions, latency/outcome and null token count; no raw chat/error payload is logged.

Flutter Asisten is an account-scoped StatefulWidget using existing constructor
injection/repository/navigation. Null fields stay empty; review precedes confirm;
unknown outcomes retain the operation/key and block edits/double taps; stale writes
require reload/review. Logout/account switch disposes old state and ignores late
responses. Voice is not enabled and input_kind accepts text only. The fake banner
states the limited capability. Manual ledger and M4 planning flows remain available.

## Verification environment and commands

Preserved HEBAT PostgreSQL volume on loopback15433, Redis6379, Firebase Auth Emulator
on9099 using demo-hebat. Existing isolated HEBAT_M0_API_36_1 AVD on emulator-5554;
no wipe of any AVD/volume. API helper8003 uses the emulator environment in the backend
README and POSTGRES_PORT=15433. M4 regression uses the same current API code on8002.
No real Google credentials or provider/billing account was used.

From backend (process POSTGRES_PORT=15433):

| Command | Observed result |
| --- | --- |
| uv run ruff check . | Pass |
| uv run ruff format --check . | Pass;36 files |
| uv run pytest --run-integration --run-auth-emulator -q |83 passed,32.52s |
| uv run python -m app.export_openapi --check | Pass |
| uv run python -m app.migrate |004 applied; repeat none/already current |

New real PostgreSQL tests cover review gating, duplicate/concurrent confirms, unique
draft confirmation with another key, rollback of ledger/metadata/receipt/link/revision,
missing/ambiguous/multiple inputs, stale sibling review/rebase, expiry, injection,
provider failure/malformed output, manual fallback, cross-account/project ownership,
message pagination, chat deletion preserving ledger, in-flight deletion/replay safety,
reference-only advisory receipts, current insight overriding old text, metadata edits,
legacy receipt compatibility and explicit timestamp at the opening-date cutoff.
M2/M4 financial/calendar/allocation regressions remain in the complete suite.

From mobile, JDK21 daemon:

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home="C:/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot"'
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test integration_test/assistant_flow_test.dart -d emulator-5554
flutter test integration_test/planning_flow_test.dart -d emulator-5554
flutter build apk --debug --no-pub
```

The initial M3 device flow passed in44s after33.8s build and5.0s install. It proves:
text income500000 produces no transaction; user correction450000 remains advisory;
explicit confirm creates one income, source freelance, category Proyek and chosen
unspecified classification; current balance1450000. A later confirmed edit400000
makes old insight visibly historical; a new insight reports1400000. Ambiguous
transfer direction stays unselected. History deletion leaves the400000 transaction
and revision3, removes drafts/messages, then a second synthetic account has no
conversations, drafts or transactions. Final reruns/build results are recorded below.

Final mobile results:

| Command | Observed result |
| --- | --- |
| dart format --output=none --set-exit-if-changed lib test integration_test | Pass;25 files, zero changes |
| flutter analyze | No issues,3.2s |
| flutter test |40 passed,4s |
| flutter test integration_test/assistant_flow_test.dart -d emulator-5554 |1 passed,44s after31.2s build/2.1s install |
| flutter test integration_test/planning_flow_test.dart -d emulator-5554 |1 passed,54s after27.9s build/1.4s install |
| flutter build apk --debug --no-pub | Pass,28.9s; normal lib/main.dart entry |
| adb -s emulator-5554 install -r mobile/build/app/outputs/flutter-apk/app-debug.apk | Success |

Normal debug APK: mobile/build/app/outputs/flutter-apk/app-debug.apk.
SHA256: de435af9a36c43b676504ea82554e795874df01684937877599892e88c3898bf.

Preparation checks also pass: python scripts/check_prep.py --workspace
(37 paths/12 arithmetic references/10 NLP shapes),
python scripts/check_delivery_contract.py --validate-schemas (6 schemas/12 payloads),
and python -m unittest discover -s tests -p test_prep_safety.py (6 tests).
These are integrity checks, separate from application/model verification.

Widget/DTO checks exercise explicit review/confirm payloads, null fields/direction,
uncertain retry identity/double taps, stale rejection, unavailable-provider manual
entry, deletion confirmation, account switch/late-response disposal and shared DTO
validation. No mock implements a financial calculator.

## Corrections and remaining gates

Initial route-inventory expectations were updated for M3; a missing test import was
fixed. Initial widget failures involved offscreen status/retry controls; the assistant
now brings operation results to the top. An existing M4 widget helper needed a frame
after ensureVisible when the optional metadata section changed layout. These failed
runs are not counted as passes. A final nullable-time validation correction permits
partial draft edits to retain an unknown effective timestamp, while still blocking
confirmation. The complete83-test backend suite was rerun afterward. No application
failure was hidden by a placeholder.

This local fake slice does not enable the chosen real D03 model. Provider allowlist,
retention/privacy evidence, live evaluation, usage reservations/budget guard and live
recovery/retry remain open. An interrupted request can leave processing history;
refresh/manual/new explicit request/deletion is available, without automatic provider
re-execution or fabricated success. Draft expiry cleanup and managed backup/account
retention enforcement remain M7. Pending mobile operations are memory-only; after
process termination inspect current history/ledger before starting another action.
ISO text date/time controls, long unpolished history, physical Android, release
signing, live Google chooser, hosted CI and iOS/macOS remain limitations. No predictive
accuracy, participant readiness or research success follows from these tests.

Next slice: M5 deterministic persisted warnings/episodes/outbox and permission-safe
in-app warnings, with fake push first. M6 live provider/voice gates remain separate.
