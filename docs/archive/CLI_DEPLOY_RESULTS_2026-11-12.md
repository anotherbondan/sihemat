# Railway CLI rollout — 12 November 2026

User mengotorisasi deploy checkout lokal melalui CLI, tanpa setup source GitHub.
Project hebat-uat (26b88864-de1b-4c20-920d-4e9404714282), production.
Source commit 228086e20ff930425a0317749e75c8ebb2cb80fc; working tree bersih
sebelum upload. Tidak membuat commit/merge, mengubah source atau runtime variables.

## Urutan dan hasil

CLI @railway/cli@5.71.0 melalui cached executable di tmp/npm-railway.
`npx.ps1` ditolak ExecutionPolicy; `npx.cmd` dan cached executable berfungsi.

1. `whoami --json`, `status --json`: authenticated, proyek/environment benar.
2. `down --service beat --environment production --yes`: PASS; readback tidak ada
   active deployment Beat sebelum memulai upload API.
3. `up --service api --environment production --ci --message "228086e chat formatting and current local features"`:
   SUCCESS, deployment bed8363b-d7f5-4ecf-b1cd-bd80451a3ef2.
4. HTTPS smoke dan full OpenAPI equality PASS, kemudian upload worker dengan
   flags/message sama dan `--service worker`: SUCCESS,
   deployment 9139e482-7211-4542-9e5a-92acb0a64bf6.
5. `ssh --service worker --environment production --identity-file tmp/railway-uat-ed25519 -- /opt/venv/bin/python -m celery -A app.worker:app inspect ping --timeout 10`:
   pong, 1 node online. Tidak menjalankan transaksi atau provider evaluation.
6. Upload `--service beat` dengan flags/message sama: SUCCESS,
   deployment 65cdc546-79c1-4cd0-b943-9b5ff48fc276.

Readback akhir: API/worker/Beat semuanya SUCCESS, masing-masing satu RUNNING
instance. Ketiga build memakai snapshot source yang sama:
sha256:1a667f9afe07b7b9f036bab7fb8bac35e6ef8b82fab4f2834467fc50a39a08be.

## Checks aktual

- `git diff --name-only 14e8a95 HEAD -- backend/migrations backend/app/core/settings.py`:
  kosong. Tidak ada migrasi baru; tidak membuat backup baru atau mengklaim managed
  backup tersedia. Existing pre-deploy migration/check tetap berjalan.
- Dari backend, `.venv/Scripts/python.exe -m pytest -q`: 309 passed, 75 skipped
  (DB/Redis integration dan auth emulator tidak dijalankan).
- `-m app.export_openapi --check`: PASS; `-m ruff check .`: PASS.
- Root `backend/.venv/Scripts/python.exe scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app`:
  PASS liveness, readiness, profile auth, ledger auth; diulang setelah worker rollout.
- Read-only GET /openapi.json dan JSON equality terhadap
  contracts/openapi-runtime-v0.2.json: PASS untuk seluruh dokumen, bukan hanya paths.

## Batas dan berikutnya

Ini bukti deployment/readiness dan worker control response, bukan UAT dua owner,
keberhasilan notifikasi atau evaluasi LLM live. Tidak mengubah provider, secret,
domain, database/Redis maupun biaya paket. Tidak membangun APK; renderer Flutter
baru tetap memerlukan build/instalasi Android. Slice berikutnya: pemeriksaan rilis
Android dan signed split APK pada backend yang sekarang sudah sesuai kontrak.
