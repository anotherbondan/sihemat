# Urutan implementasi - satu slice per tugas

5 Nov Indonesian chat context implemented locally: versioned vocabulary/prompt,
structured examples and informal routing. See
[language evidence](INDONESIAN_LANGUAGE_RESULTS_2026-11-05.md).
Next: PostgreSQL acceptance and separately authorized synthetic live evaluation.

4 Nov chat room presentation slice complete locally: hide confirmed/expired drafts,
format replies and focus newest answer. See
[CHAT_ROOM_POLISH_RESULTS_2026-11-04](CHAT_ROOM_POLISH_RESULTS_2026-11-04.md).
Next: physical long-history/pagination acceptance and separately requested APK build.

4 Nov RQ2 Railway rollout complete: API/worker/one Beat SUCCESS, no-op migrations,
final hosted smoke and OpenAPI parity PASS. See
[RQ2_RAILWAY_RESULTS_2026-11-04](RQ2_RAILWAY_RESULTS_2026-11-04.md).
Next: synthetic physical8-task rehearsal; managed backups remain unresolved.

4 Nov RQ2 functional follow-up implemented locally: short simulation clarification,
monthly comparison and standalone warning resume refresh. See
[RQ2_FUNCTIONAL_RESULTS](RQ2_FUNCTIONAL_RESULTS.md). Next: isolated PostgreSQL
context/replay verification and authorized matching-release physical8-task rehearsal.

4 Nov lightweight release slice: shadcn replaced with Material/local fonts,
parallel reads/lazy chat implemented, latest-only conversation API added with legacy
fallback, and split APKs built. Tests/analyzer/device UAT skipped at user request.
Backend rollout and physical acceptance remain next. See
[LIGHTWEIGHT_RELEASE_2026-11-04](LIGHTWEIGHT_RELEASE_2026-11-04.md).

4 Nov appendix chat slice: bounded summary/category/projection/simulation routing
implemented and locally verified; transaction confirmation remains separate.
See [CHAT_QUERIES_RESULTS_2026-11-04](CHAT_QUERIES_RESULTS_2026-11-04.md).
Matching backend rollout, updated APK and physical8-scenario acceptance remain next.

3 Nov provider diagnosis/fix complete: signed APK0.1.2+3 installed, user accepted
updated fallback notice, physical live draft reached review without agent ledger
confirmation. Gemini primary retained; bounded DeepSeek/DeepInfra ZDR fallback
verified. API/worker/one Beat SUCCESS, hosted smoke PASS.195 backend unit tests,
87 real-PostgreSQL targeted tests and86 Flutter tests PASS. Full NLP evaluation/
fresh-login/two-owner UAT and managed backups remain separate. See
[OPENROUTER_DIAGNOSIS_2026-11-03](OPENROUTER_DIAGNOSIS_2026-11-03.md).

3 Nov user-directed budget-block removal deployed: API/worker/one Beat SUCCESS,
hosted smoke PASS, unchanged schema. Physical APK synthetic draft retest still
returned unavailable; superseded by the diagnosis above. Managed backup
attempt refused by Railway's Pro-only restriction. See
[BUDGET_BLOCKING_REMOVAL_2026-11-03](BUDGET_BLOCKING_REMOVAL_2026-11-03.md).

Release rebuild (3 Nov): compilation of the latest UI repaired;85 Flutter tests
PASS, signed production APK rebuilt and verified. No backend deployment/device
installation in this slice. See [ANDROID_RELEASE_2026-11-03](ANDROID_RELEASE_2026-11-03.md).

UAT access fix (2 Nov): owner-approved all-Google membership deployed; the user
confirmed the formerly rejected account now loads consent and proceeds. Release
APK0.1.1+2 built;56 relevant backend tests and69 Flutter tests PASS. See
[UAT_ACCESS_RESULTS](UAT_ACCESS_RESULTS.md).

Android delivery update (2 Nov): signed release APK0.1.0+1 built, signature and
Firebase certificate registration verified;65 Flutter tests PASS. Native FCM
delivery/tap passed on the earlier debug client; release-device tests and funded
Gemini evaluation remain. See [ANDROID_RELEASE_RESULTS](ANDROID_RELEASE_RESULTS.md).

Deployment slice (2 Nov): Railway API/worker/one Beat/PostgreSQL/Redis are now
running at https://api-production-fc736.up.railway.app. Initial migrations, HTTPS
smoke, schema parity, live Firebase reads and worker/scheduler checks pass. See
[RAILWAY_RESULTS](RAILWAY_RESULTS.md). Next: signed Android connection/device UAT,
reviewed live-provider evaluation and managed backup restoration/expiry evidence.

Earlier recovery slice (2 Nov): restore functional Flutter paths, complete local
voice/push/lifecycle/provider features and prepare reproducible deployment. See
[MVP_RELEASE_RESULTS](MVP_RELEASE_RESULTS.md) for current implementation and exact
verification. User deferred credential/deployment execution while finishing features.
M6 live evaluation, signed physical-device acceptance and M7 hosted/operational
acceptance remain separate gates; historical milestone absence statements below
must not override the newer evidence.

## Delivery overlay — user plan 2026-10-25

Full documented MVP target: **31 Oct 2026 23:59 WIB**, signed Android APK plus
working Railway backend. Two full-time developers, daily 17:00–18:00 WIB integration;
calendar/ownership/checkpoints in [TEAM_WORKFLOW](TEAM_WORKFLOW.md). Seven-day study
follows accepted delivery; iOS checks separate. This overlay changes sequencing,
not acceptance: 26 Oct M0/M1 baseline; 27 Oct M2; 28 Oct M4 and warning predicates;
29 Oct M3/M6 AI/voice; 30 Oct M5/M7 lifecycle/UAT; 31 Oct fixes/release evidence.
Each remains a reviewable slice. Failed gates are incomplete work at the deadline.

Preparation guides/contracts are committed. M0 backend/infra and Flutter baseline
are implemented and locally verified, including Android build/emulator flow.
iOS build is unverified pending macOS/Xcode; hosted CI has not run. See STATUS and
M0_RESULTS. M1 local identity/profile slice is verified in M1_RESULTS; live Google
configuration/device verification remains pending. M2 ledger evidence is in M2_RESULTS;
M4 confirmed schedules/projections/simulation implementation is recorded in M4_RESULTS;
M3 fake text/history evidence is in M3_RESULTS; M5a persisted warning episodes are
implemented; M5b local fake preferences/outbox/worker/mobile flow follows in M5_RESULTS.

M2 ledger-first implementation and evidence are recorded in M2_RESULTS; R02 is partial
with participant onboarding gates remaining. M5 local fake lifecycle is implemented;
M6 non-UI synthetic/provider readiness is recorded in M6_RESULTS; live/voice M6
and deployment M7 remain incomplete; M3 fake/M4
local evidence is in M3_RESULTS/M4_RESULTS. M1 live acceptance remains incomplete. The [SETUP_AUDIT](SETUP_AUDIT.md) is historical
(17 Oct); M0 evidence is refreshed in STATUS. Preparation document completion is
not feature completion. Setiap slice: baca konteks relevan -> acceptance -> implementasi
minimal -> checks nyata -> update STATUS -> handoff. Prioritaskan backend core
terlebih dahulu, kemudian Flutter vertical flow yang memakainya.

## M0 - reconcile repo dan development baseline
Inspect repo/git/toolchains, map kit paths, pilih/pin dependencies dan runtime,
scaffold FastAPI + Flutter bila belum ada, fake provider interfaces, health route,
local DB/Redis connectivity, lint/tests/check scripts dan CI yang benar-benar
menjalankannya. Preserve scoped AGENTS. Belum menjalankan paid providers.
Done: fresh install terdokumentasi, lockfiles, health smoke, minimal meaningful
API smoke + Flutter initial UI test, real command matrix. Jika Flutter tidak ada,
selesaikan bagian backend dan laporkan mobile checks blocked, jangan klaim M0
penuh selesai. Jangan membangun seluruh fitur produk pada prompt M0.

### Breakdown M0 setelah audit setup

Kerjakan berurutan; setiap bagian mempunyai evidence sendiri. Jangan membuat
seluruh struktur fitur M1-M7 pada baseline ini.

| Slice | Pekerjaan | Acceptance dan bukti |
| --- | --- | --- |
| M0a - histori dan runtime | Init Git lokal tanpa commit otomatis, periksa ignore rules, siapkan uv, selaraskan Python lokal/CI dan pin toolchain | `git status` tersedia, rahasia/generated files diabaikan, uv dapat dijalankan, pilihan versi dan perintah tercatat |
| M0b - infra lokal | Aktifkan engine Docker, konfigurasi lokal, pin images/digests, jalankan PostgreSQL/Redis | Compose config lulus, kedua service healthy, koneksi DB/Redis nyata berhasil; jangan hapus volume untuk reset |
| M0c - backend baseline | FastAPI minimal, settings tervalidasi, liveness/readiness, koneksi DB/Redis, fake LLM/STT/push interfaces; dependencies terkunci | Fresh `uv sync --frozen`, Ruff dan pytest lulus; API smoke serta dependency-down test menunjukkan kegagalan secara jujur, tanpa provider live |
| M0d - mobile baseline | Flutter Android/iOS minimal dengan AGENTS terpelihara; layar Indonesia untuk health backend, konfigurasi URL lokal, loading/error/retry | pubspec.lock, formatter/analyze/widget tests lulus; Android debug build dan smoke pada emulator/device; iOS build dicatat blocked sampai macOS/Xcode tersedia |
| M0e - verifikasi dan handoff | Fresh-install guide, CI aplikasi nyata, selaraskan prep checker untuk workspace development, update QUALITY/STATUS | Commands dijalankan dari paths yang terdokumentasi, hasil/blocked tercatat; CI preparation tetap dibedakan dari backend/mobile tests |

M0a tidak bergantung pada Docker; M0c unit/API checks dan M0d widget checks dapat
maju ketika infra/device terblokir. Connectivity dan device smoke tetap wajib
dibuktikan terpisah. Saat mengubah prep checker, bedakan pemeriksaan paket tanpa
rahasia dengan workspace yang memiliki `.env`/`.venv`; jangan sekadar menghapus
perlindungan secrets. Database migration/schema domain dimulai pada slice yang
membutuhkannya; jangan membuat ledger atau auth sementara pada health baseline.

Historical 17 Oct audit: Python/Flutter/Compose tersedia; uv belum ada, folder belum Git,
Docker Engine tidak terhubung, Android licenses belum lengkap. Tinjau lisensi
sebelum menerima; Visual Studio Windows desktop bukan prasyarat target Android/iOS.
Versi final dependencies dan kompatibilitas Java/Gradle dibuktikan selama M0,
bukan dianggap lulus dari output doctor.
Refresh 25 Oct: Git and uv paths now available; see STATUS for actual evidence.

## M1 - identity dan ownership sebelum data pribadi
Implement Firebase Google sign-in D02, verified ID-token ownership, profil owner,
migration, login/logout
storage, permission boundaries, fake identity hanya pada fixtures/tests.
Done: authenticated owner filter untuk contoh resource, invalid/expired token
failure, A tidak bisa akses B, tidak ada bypass pada participant environment.

## M2 - manual transaction -> dashboard (vertical slice pertama)
Scope refinement from user plan: opening anchor and optional safe threshold only;
confirmed income/expense schedules move to M4. Keep full financial onboarding
visibly incomplete; route ledger access by opening anchor. Evidence: M2_RESULTS.
Opening anchor/onboarding, Decimal ledger, dates, exact totals, manual form, confirm
Save, duplicate-safe create, edit/delete and dashboard. No LLM dependency.
Done: ledger fixtures + real DB idempotency/ownership integration, Flutter form
errors/double-tap state, balance reconciliation. Current simple threshold risk
indicator boleh dibuat, worker/push belum dibutuhkan.

## M3 - NLP draft dan assistant history
Schema -> fake LLM -> draft UI -> correction -> confirmation. Read-only dashboard
insight via backend; history owner-only and deletion. Real provider behind flag,
selected model/config per D03; no automatic fallback. Confirmation tidak tertanam di chat
parser. Done: ambiguous/multiple inputs, stale/duplicate drafts, prompt injection,
provider outage manual fallback, history deletion preserving confirmed ledger.
Local fake implementation/verification: [M3_RESULTS](M3_RESULTS.md). Live D03 model,
provider routing/privacy/evaluation/budget gates remain M6; no NLP accuracy claim.

## M4 - projections dan what-if
Expand confirmed schedules; occurrence allocations; 30d/3m/6m/12m, assumptions,
late/uncertain data, simulation read-only, confirm estimated changes separately.
Done: golden fixtures + recurrence month-end/leap-day + double-count prevention
+ scenario leaves persisted state unchanged. Simulasi UAT 500000 dan 200000/bulan.
Local implementation/evidence: [M4_RESULTS](M4_RESULTS.md), including real PostgreSQL,
Firebase Emulator and Android two-account flow. Participant/live gates remain open.

## M5 - deterministic warnings dan notification lifecycle
M5a: persisted current/forecast/deterioration episodes, atomic financial-write hooks
and authenticated refresh implemented. Evidence: [M5_RESULTS](M5_RESULTS.md).
M5b: preferences/device state, retry-safe outbox/fake dispatch, one Beat entry and
shared owner jobs plus Flutter warning review/native permission seam implemented.
See M5_RESULTS for actual checks and remaining live FCM/device/participant gates.

Persist current/forecast warnings + retry-safe episodes/outbox; shared service
called on relevant writes/refresh and worker; one Beat schedule. Fake FCM dahulu.
D07 policy/jadwal/cooldown dan deterioration sudah dikonfirmasi; implement/test them; list
fitur OPEN sebagai outstanding, jangan menyatakan seluruh R12 selesai.
Done: denied initially, revoked later, LLM/FCM outage, duplicate/stale tasks,
preferences changed while queued, in-app risk always accessible, generic payload.

## M6 - voice dan external adapter readiness
Non-UI local evaluator/schema validation and isolated in-process cost guard are
implemented in [M6_RESULTS](M6_RESULTS.md). Fake-only; cross-process persistence,
live routing/privacy/credentials/caps and Android/iOS voice remain acceptance gates.

Google Cloud STT D04/privacy verification, transcript preview+explicit Send, temp audio cleanup;
LLM candidate eval using synthetic cases; final model/routing policies + cost
reservation guard; opt-in real FCM with platform setup. Provider retention tidak
boleh dianggap sama dengan retention aplikasi. Pin configs used for evaluation.
Done: microphone denied, cancel/error cleanup, transcript correction, schema
compliance and semantic eval report, provider outage and budget exhaustion.

## M7 - participant readiness dan UAT
PIC/hosting/consent decisions, operational retention+backups, secrets/TLS, account
isolation, restore/purge dry run, two-user smoke and all appendix UAT scenarios.
Usability questionnaire/research interview remain research workflow, not automatic
app grading. Kumpulkan real evidence; jangan mengisi skor SUS/hasil wawancara palsu.
Done: checklist evidence + known limitations, synthetic fixture demo, runnable
operator instructions. Deployment peserta hanya dalam otorisasi tugas yang ada.

## Template definition of done setiap slice
- Requirement IDs dan behavior yang berubah jelas.
- Working path + relevant failure/boundary tests, tanpa live spending default.
- Contract/documentation diperbarui bila behavior berubah.
- Exact check commands, results dan blocked environment dicatat.
- Tidak ada pending duplicate domain formula, secrets, unrelated rewrites atau
  claim 'production ready' untuk menyembunyikan open decisions.
