> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Merge verification — 27 Oct 2026

Scope: resolve the six conflicts against the current branch's M5a/M5b baseline,
retain the incoming Ubuntu 24.04 backend/preparation runners, remove the extra
planning `recompute` hook and duplicate warning paths in the health test.
No new feature or merge commit. Historical M5_RESULTS evidence is preserved.

Retained current-branch files: `backend/app/services/ledger.py`,
`backend/app/services/warnings.py`, `backend/app/warning_routes.py`,
`backend/migrations/005_warnings.sql`, `docs/archive/M5_RESULTS.md` and the M5 descriptions
in `docs/STATUS.md`. Planning continues to reconcile once inside its transaction.
The warning API, D07 comparison, migration 006 and notification lifecycle remain
compatible with that baseline.

## Checks run for this merge

Windows, Python 3.13.7; backend commands run from `backend`.

| Command | Result |
| --- | --- |
| `uv run ruff check .` | Pass |
| `uv run ruff format --check .` | Pass; 44 files already formatted |
| `uv run python -m app.export_openapi --check` | Pass; runtime contract matches |
| `uv run pytest` | 52 passed, 54 infrastructure cases skipped; 4.42s |
| `node ../tmp/m5-tools/node_modules/firebase-tools/lib/bin/firebase.js emulators:exec --config ../firebase.json --project demo-hebat --only auth "uv run pytest --run-integration --run-auth-emulator"` | 106 passed, no skips; 49.12s; wrapper exit 0 |
| Root: `python scripts/check_prep.py --workspace` | Pass; 37 paths, 12 reference arithmetic cases and 10 NLP expectation shapes; preparation only |
| Root: `python scripts/check_delivery_contract.py` | Pass; structural design integrity only |
| Root: `python -m unittest discover -s tests -p test_prep_safety.py` | 6 passed |
| Root: `git diff --check` and `git diff --cached --check` | Pass |
| Root: `git diff --name-only --diff-filter=U` and `git ls-files -u` | No unmerged entries after staging |
| Conflict marker scan of tracked files | No markers |

Docker Desktop was initially stopped. Started it and ran
`docker compose -p hebat up -d --wait db redis` from root with
`$env:POSTGRES_PORT='15433'`; both existing services became healthy. The full test
command used the same process port override and the existing cached Firebase CLI
15.34.1. Its temporary Auth Emulator shut down successfully afterward. Tests use
isolated synthetic schemas and cover ownership, idempotent confirmation,
warning recovery/deterioration, denied/revoked push and real Redis/Celery work.

Read-only inspection of `schema_migrations` compared SHA-256 checksums against
the retained migration files: versions 001–006 all match. No public-schema
migration, reset, data rewrite or migration-record rewrite was performed. An
environment with the incoming alternative 005 remains incompatible: preserve its
data and migration record, report the mismatch, and design a separately reviewed
forward migration before using this baseline there.

Hosted Ubuntu CI, mobile/device checks, live providers and deployment were not
run in this merge task. Existing M5 limitations remain in M5_RESULTS. Next slice:
the documented M6 provider-readiness work; the merge remains uncommitted for review.
