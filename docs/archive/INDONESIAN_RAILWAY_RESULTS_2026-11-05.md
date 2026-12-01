> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Indonesian chat Railway rollout — 5 November 2026

User authorized committing and deploying current changes without rerunning tests.
Application commit: `2856887` (`feat: improve Indonesian chat understanding`).
Target: existing hebat-uat project `26b88864-de1b-4c20-920d-4e9404714282`,
production environment. Source uploaded from repository root; no Git push.

## Rollout and evidence

Used existing Railway CLI5.71.0 and authenticated session outside the sandbox.
Stopped old Beat with `railway down --service beat --environment production --yes`.
Status readback confirmed no active Beat before replacement. Uploaded API, waited
for SUCCESS, then worker SUCCESS, then one Beat from the same application commit:

`railway up --service ROLE --environment production --project 26b88864-de1b-4c20-920d-4e9404714282 --detach --message '2856887 Indonesian chat understanding'`.

| Service | Deployment | Final status |
| --- | --- | --- |
| api | d3d94f7c-1bdd-4ee0-8919-423683a507b9 | SUCCESS / 1 RUNNING |
| worker | 442ce325-dd2d-4861-b81d-34d4714530ad | SUCCESS / 1 RUNNING |
| beat | 841ccccc-4a74-4424-891a-654dfb4fd0a3 | SUCCESS / 1 RUNNING |

API startup logs: `Applied: none (already current)`, application startup complete,
Uvicorn listening on port8000. Worker startup reports concurrency1 and the
hebat-warnings queue; Beat startup reports PersistentScheduler. Final Railway
status readback confirmed one RUNNING instance per application service and both
PostgreSQL and Redis SUCCESS /1 RUNNING at their unchanged deployment IDs.

API origin retained: https://api-production-fc736.up.railway.app.
No IaC apply, variables/credentials/model changes, database reset, backup operation,
mobile build or explicit live-provider evaluation was performed.

## Limits and next slice

Per user instruction, no tests, lint, smoke script, schema comparison or provider
evaluation was rerun. Platform readiness/startup evidence is not functional UAT
or proof of language accuracy. Existing local test evidence remains in
[language results](INDONESIAN_LANGUAGE_RESULTS_2026-11-05.md).
Managed backup/restore acceptance remains unresolved as previously documented;
no new backup protection is claimed. Next: physical-device synthetic chat UAT
for Indonesian expressions and explicit draft review/confirmation.
