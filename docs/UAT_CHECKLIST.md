# Android participant UAT checklist

Status: execution pending. Local automated tests are not participant UAT.
Use synthetic accounts/data for release rehearsal before enrolling actual participants.
Record build/commit, API URL/version, schema, device/OS, timestamp, expected/actual,
pass/fail, artifact and tester. Do not place private financial inputs or credentials
in technical logs/evidence. Research owner reviews consent/contact/withdrawal first.

| Requirement | Scenario and acceptance | Actual UAT |
| --- | --- | --- |
| R01 | Release Google login, restore session, logout from profile, switch A/B; no old-owner forms/history/warnings remain | Pending |
| R02/R10 | Review opening balance and safe threshold; separately confirm income/expense coverage and push preferences; unknown fields stay visibly incomplete | Pending |
| R03/E01 | Create/edit/delete manual transaction; double tap/retry commits once; stale revision requires reload | Pending |
| R04/R06 | Freelance Rp500000 through text; correct amount/category/classification, review, confirm; no transaction exists before confirmation | Pending |
| R05 | Microphone denied/unavailable, cancel/navigation/background, visible 55s limit, editable transcript; explicit Send and separate draft confirmation | Pending |
| R07 | Current-month income/expense/category summary matches confirmed ledger; insight comes from current backend snapshot | Pending |
| R08 | Confirm schedules/partial realization; calculate 30d/3m/6m/12m, inspect assumptions and incomplete/overdue states; no double counting | Pending |
| R09 | Enter purchase Rp500000/date and separate Rp200000 monthly reduction on a selected schedule; baseline/ledger remain identical | Pending |
| R11/R12 | Trigger current/forecast/earlier-shortfall episodes with fixtures; resolve/reopen; warning survives provider/worker failure | Pending |
| R13 | Deny then grant/revoke push, resume/restart, token refresh, foreground/background/cold-start notification and tap; core features work throughout | Pending |
| R14 | View/delete chat with confirmation; confirmed transactions remain; delayed responses cannot resurrect chat | Pending |
| R15 | Notice acceptance/version change, withdrawal/self account deletion, pending identity cleanup; another account unaffected; isolated backup restore/deletion replay | Pending |
| R16/E03 | Selected live model's synthetic evaluation recorded; malformed output/outage uses deterministic/manual recovery; only reviewed bounded fallback is allowed, never missing-key switching or legacy budget blocking | Pending |
| Release | Signed APK install/update, certificate/checksum, HTTPS readiness/schema, one Beat, worker/outbox, large text/TalkBack, cost dashboard | Pending |

Correctness expectations come from deterministic backend fixtures. Do not infer
model accuracy, predictive accuracy, usability scores or research outcomes from unit
tests. Seven-day study starts only after accepted delivery. Keep actual questionnaire
and interview data separate under the research owner's declared retention policy.
