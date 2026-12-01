> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# RQ2 Railway rollout ? 4 November 2026

User explicitly requested deployment after the RQ2 implementation and APK build.
Rolled out local working tree based on6935fe5, including uncommitted RQ2 changes,
to existing hebat-uat project26b88864-de1b-4c20-920d-4e9404714282 / production.
No Git commit/push, IaC apply, service creation, variable/credential/model change,
account data write, provider call or device action was performed.

## Source and prerequisites

- Existing authenticated Railway CLI5.71.0 under ignored tmp/npm-railway was used.
- Target status confirmed all five existing services before deployment. Baseline
  HTTPS/API/dependency/auth smoke passed.
- Image uses existing Dockerfile allowlist; ignored environments, credentials and
  signing files were not deliberately included. No --no-gitignore flag.
- Prior local implementation evidence:240 backend tests PASS,75 DB/emulator
  deselected;129 Flutter tests PASS; analyzer/OpenAPI/scoped Ruff clean. These
  were not rerun during rollout; they are separate local evidence.
- Migration SQL unchanged since3f96453 (2 November), checked with
  `git diff --quiet 3f96453 -- backend/migrations`. API pre-deploy log confirmed
  `Applied: none (already current)`.
- Manual PostgreSQL volume backup was attempted through the discovered Railway
  GraphQL volumeInstanceBackupCreate mutation. Railway refused: manual backups
  and schedules require Pro. No plan upgrade, restore or backup protection claimed.
  Initial malformed CLI/GraphQL attempts did not execute the mutation. Proceeded
  with schema-unchanged code deployment; managed backup acceptance remains open.

## Deployment sequence and final state

Stopped old Beat with `railway down --service beat --environment production --yes`;
verified no RUNNING active Beat deployment before replacing any application role.
Uploaded checkout from repository root with explicit project/service/environment:
`railway up --service ROLE --environment production --project 26b88864-de1b-4c20-920d-4e9404714282 --detach --message ...`.
API deployed first, verified SUCCESS, smoke and hosted schema; worker uploaded
next and verified SUCCESS before uploading one Beat. Existing configuration kept.

| Role | Final deployment | Status / instances |
|---|---|---|
| api |b153bde5-c4ad-4192-acca-765a5f485aa3|SUCCESS /1 RUNNING|
| worker |4b9cb7da-8a79-421a-a6e3-27222fafb3e2|SUCCESS /1 RUNNING|
| beat |b0ea288b-3878-4a41-b9c4-42db871d43b1|SUCCESS /1 RUNNING|

PostgreSQL and Redis remained SUCCESS /1 RUNNING each; neither was redeployed.
Final readback around20:19 WIB. Running counts were checked across active
application deployments, not inferred only from desired numReplicas.

65 Docker image-input files (Dockerfile, locked backend dependencies, app,
migrations, contracts and synthetic fixtures) were hashed into ignored
`tmp/rq2-deploy-manifest.json`. Manifest SHA-256:
`9592e5060f9ba4ebcf55054cb51005c0c6b784d067197c04a582365add9b8387`.
All65 file hashes matched again after the three uploads; docs/test-only edits
outside the image allowlist do not change the application image. This is a local
input manifest, not a remote signed image attestation.

## Final verification

- `backend/.venv/Scripts/python.exe scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app` from root: PASS liveness, readiness
  (PostgreSQL/Redis up), unauthenticated profile rejection and ledger rejection.
  Run before API upload, after API SUCCESS, and after final Beat SUCCESS.
- Read-only HTTPS `/openapi.json` parsed and compared for exact equality to
  contracts/openapi-runtime-v0.2.json: PASS after API rollout and final rollout.
  Includes latest_only conversation option and selection_order marker schema.
- API startup log: application startup complete and Uvicorn running; migration
  pre-deploy no-op confirmed. Worker/Beat platform SUCCESS and running instance
  counts verified. No worker job or authenticated financial flow was triggered.
- `git diff --check`: PASS. Existing working tree and staging preserved.

## Availability and remaining checks

Updated backend code now serves https://api-production-fc736.up.railway.app,
including deterministic financial queries/latest-only selection and short
simulation clarification. The previously built RQ2 APK targets this origin.
Authenticated draft?review?confirm, persisted conversational clarification,
two-owner isolation, provider live quality, scheduler task execution and physical
notification-denied/revoked acceptance were not exercised in this deployment.
All8 full participant task statuses remain PARTIAL until those gates have evidence.
Next slice: physical8-task rehearsal with synthetic study data and accepted notice.

CLI commands/semantics checked against official documentation:
[upload/deploy](https://docs.railway.com/cli/up),
[deployment state](https://docs.railway.com/cli/deployment),
[stop deployment](https://docs.railway.com/cli/down).
