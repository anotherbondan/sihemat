> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Indonesian chat context — 5 November 2026

User-selected scope: all existing chat intents, prompt/examples rather than
fine-tuning. No model/routing changes, deployment, paid calls or mobile build.

Static `indonesian.py` guidance supplies student vocabulary and HEBAT authority
boundaries to both primary and fallback transports. Four structured examples
cover informal amounts, relative dates, ambiguous transfers and multiple items.
Only allowlisted server date context enters prompts; original input is preserved.
Prompt `hebat-id-v2` and language `id-student-v1` appear in metadata/evaluation.
Fake evaluation explicitly marks that the prompt is not applied.

Router adds informal summary/category/projection/purchase/reduction expressions,
conservatively clarifies negation and mixed transaction/financial questions,
and lets recognized new informal queries supersede pending simulation context.
Existing exact Decimal simulation amount parsing already handles rb/ribu/jt/juta.
No API/schema/confirmation/financial arithmetic changes.

Checks from `backend`, using `.venv/Scripts/python.exe` (outside sandbox because
the sandbox cannot execute its base Python):

- `-m pytest -q`: 289 passed, 75 integration/emulator tests skipped.
- `-m app.evaluation.llm_eval`: 10 existing fake fixtures PASS; not NLP accuracy.
- `-m app.export_openapi --check`: PASS.
- `-m ruff check` on changed Python modules/tests: PASS.
- `-m ruff format` on changed Python modules/tests completed.
- Root `git diff --check`: PASS (Git reports an LF/CRLF normalization notice).

49 new local checks include 40 held-out intent expressions, seven nominal cases,
schema-valid prompt examples/context exclusion, and pending-context replacement.
Existing fallback transport tests additionally assert identical primary/fallback
messages and actual prompt metadata. Fake/provider transport fixtures do not
establish semantic extraction accuracy, ownership or concurrency in PostgreSQL.

Remaining: real PostgreSQL/emulator acceptance, separately authorized synthetic
live-model evaluation (including extraction slang/ambiguity), then any deployment.
Vocabulary remains bounded; unsupported utterances may still require clarification.
