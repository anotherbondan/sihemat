> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# APK live LLM connectivity check — 3 November 2026

Later same-day resolution: [provider diagnosis and fallback](OPENROUTER_DIAGNOSIS_2026-11-03.md)
records the fixes and a successful physical APK0.1.2+3 live draft. This document
retains the earlier failed connectivity evidence.

## Observed result

One synthetic message was sent from the USB-connected physical Android device
using installed package `id.ac.ui.hebat`, version `0.1.1` / code `2`.
At 09:24:35 WIB the Asisten transaction composer submitted
`Hari ini beli makan Rp20.000`. The application displayed that message followed
by `Draft sementara tidak tersedia`. No draft was confirmed and no ledger write
was performed. One synthetic conversation was created and retained; no existing
account data was deleted, reset, or reinstalled. No automatic retry was performed.

- APK → authenticated hosted backend: PASS (dashboard, assistant conversations,
  and persisted unavailable reply loaded).
- Complete APK → live LLM → valid displayed draft: FAIL.
- Whether this request reached OpenRouter, incurred a bill, or failed before
  transport: UNVERIFIED. Do not equate an unavailable reply with provider contact.

## Checks actually run

- Android SDK `adb devices -l`: one authorized physical Android device.
- `adb shell dumpsys package id.ac.ui.hebat`: versionName 0.1.1, versionCode 2.
- ADB UI inspection and input: opened installed app, navigated to Asisten,
  created a conversation, entered synthetic text, tapped Send once, inspected reply.
  Initial consent-loading view resolved without changing consent.
- `backend/.venv/Scripts/python.exe scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app`:
  liveness, readiness, profile-auth and ledger-auth checks all PASS.
- Railway CLI `variable list --service api --environment production --json`,
  filtered in memory before output: adapter `openrouter`, model
  `google/gemini-2.5-flash-lite`, provider `google-ai-studio`; lifetime cap USD5,
  owner daily cap USD1, request cap USD0.42. No secret values printed or saved.
- Railway CLI `ssh --service api --environment production -i tmp/railway-uat-ed25519 -- /opt/venv/bin/python -m app.maintenance budget`:
  FAIL, SSH banner exchange timed out at port22. Budget snapshot not obtained.
- API recent-log filter returned no matching diagnostic evidence. It does not
  establish that no provider request occurred.

## Limits and next diagnostic slice

Follow-up: the owner reports no upstream request in the OpenRouter dashboard.
This is user-reported evidence, not an independently inspected activity export.
It supports investigating pre-transport failures but does not distinguish an
internal rejection from an HTTP rejection before model generation. A subsequent
direct SSH check with BatchMode and a 12-second connection timeout also failed
during banner exchange on port22. No additional LLM request was sent.

The server catches adapter/budget/output-validation exceptions and returns the
same unavailable state. The transport also masks underlying failures; current
metadata cannot identify the specific cause. Credits/key validity and actual
provider activity were not independently verified. The CLI did not expose the
API-key value; this is not evidence of a missing key.

Source inspection shows a conservative maximum reservation of USD0.4194304 per
attempt with the checked-in context/rate settings. Failed/uncertain provider
attempts retain reservations. Thus an internal budget block remains a hypothesis,
not a confirmed diagnosis. No reservations were released or caps increased.

Next slice: restore read-only server diagnostics and inspect budget state;
add safe failure-category/status metadata if necessary (no keys, raw chat,
provider bodies, or arbitrary exception text). Reconcile uncertain bills against
provider evidence before releasing any reservation. No backend code change,
deployment, or APK rebuild was performed in this connectivity check.
