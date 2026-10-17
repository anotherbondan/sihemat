# Kontrak API draft v0.1

Ini kontrak desain, belum endpoint terimplementasi/OpenAPI hasil runtime. M1-M6
menghasilkan DTO typed dan OpenAPI aktual dari FastAPI, lalu menyelaraskan klien.
Base `/api/v1`; semua domain route terautentikasi. Owner hanya dari verified
current_user. Amount strings dua pecahan, currency IDR; timestamps offset-aware.
Dates schedule memakai timezone profil; ID opaque server-generated. Listing
memakai cursor/limit, bukan seluruh histori tanpa batas.

## Konvensi
Errors: `{ "error": { "code": "DRAFT_STALE", "message": "Periksa ulang draf.",
"request_id": "...", "details": {} } }`. Details tidak memuat data akun lain.
401 unauthenticated; 404 absent/not-owned resource; 409 stale/duplicate key with
changed payload; 422 invalid/ambiguous required financial fields; 429 rate limit;
503 integration unavailable. Draft extraction yang ambigu adalah sukses draft
needs_clarification, bukan ledger commit atau server error.

Write financial state memakai Idempotency-Key per owner+operation+body hash.
Same key/same body replay result; changed body conflict. Unique constraint dan
atomic DB transaction, bukan hanya Redis lock. Key retention/window ditetapkan
M2 dan didokumentasikan (bukan TTL karangan yang mengizinkan double commit).
Draft confirm juga unique draft->transaction, tetap aman setelah key expiry.
expected_revision menghindari apply usulan berdasarkan state yang kedaluwarsa.

## Permukaan endpoint target
| Method/path | Kontrak inti |
| --- | --- |
| GET /health/live, GET /health/ready | Live process vs DB readiness, jangan expose secrets; worker health dipantau terpisah |
| GET/PATCH /profile | Timezone/preferences, expected_revision, pemisahan threshold dan izin OS |
| PUT /onboarding | Saldo/waktu acuan, income/expense assumptions, threshold dan preferensi; incomplete jelas |
| POST /transactions | Manual confirmed action, amount/kind/occurred_at/category/note; idempotent |
| GET /transactions | Owner list, date/category filters, pagination |
| PATCH/DELETE /transactions/{id} | Expected revision, recompute/invalidate, allocations consistent |
| POST /transaction-drafts | text, input_kind=text/voice_transcript, reference timestamp server; no user_id |
| PATCH /transaction-drafts/{id} | Koreksi yang belum commit; status dan version diperbarui |
| POST /transaction-drafts/{id}/confirm | Expected draft version + financial revision; transaction atomic; user-owned draft |
| GET /dashboard | period start/end, opening/current balance, totals, category summary, source revision |
| POST /projections | horizon=30d/3m/6m/12m, snapshot basis; return timeline/min balance/assumptions/warnings |
| POST /simulations | baseline revision + hypothetical occurrences/expense adjustment; read-only result |
| POST /assumption-proposals/{id}/confirm | Perubahan estimasi/classification/schedule; explicit consent, expected revision |
| GET /warnings | In-app states independent of push permission, freshness/reconciliation metadata |
| PATCH /warning-preferences | enabled types, push opt-in, snooze policy if configured |
| PUT/DELETE /devices/{id} | Owner binding, current permission authorized/denied/unknown, platform token lifecycle |
| GET/POST /conversations/{id}/messages | Owner-only, bounded context, server action classification, message pagination |
| DELETE /conversations/{id} | Remove chat/pending sources; do not delete confirmed ledger |

Auth route family/provider endpoint, transcript route/on-device boundary and account
purge operations are chosen in M1/M6; their absence from this draft is not permission
to skip auth, voice or retention. Record selected routes in runtime OpenAPI.
Assistant chat must route write intentions to proposal/confirm flows. It may call
read-only deterministic services for dashboard/projection/simulation; no arbitrary
SQL or writable LLM tools. Quote scenario amounts only after server validation.

## Draft shape
The provider-facing object conforms to [schema](../contracts/transaction-draft.schema.json).
Backend enriches validated output with draft_id, owner internal-only, expires_at,
draft_version, base_financial_revision and confirmation metadata. These server
fields are not accepted from LLM output. Provider draft menggunakan `occurred_on` (local date). Confirmation UI juga
menampilkan waktu efektif/timezone yang akan disimpan sebagai `occurred_at` dan
presisi sumber (date atau timestamp). Default waktu harus terlihat dan dikonfirmasi;
ambiguity pada opening cutoff meminta klarifikasi, bukan presisi waktu karangan.
Missing fields remain null with an explicit question; UI does not replace null by zero/current date silently.
Manual API creation needs no AI draft but must represent a deliberate Save action.
Draft valid only if all needed fields are resolved and reference/ownership match.

## Versioning and freshness
Any ledger/opening/assumption change increments financial_revision; threshold or
warning preference updates also invalidate affected risk results with a revision.
Every numerical AI explanation is tied to a snapshot version/as_of. Stale result
is visibly stale or recomputed; never silently apply it. JSON Schema is draft;
run contract parity tests when generating Pydantic/Flutter DTOs in M3.
