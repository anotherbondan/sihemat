> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Schedule repair, 11 November 2026

Scope: repair the existing confirmed-schedule flow (M4), reachable from
Profile > Jadwal and Proyeksi > Jadwal. Acceptance: ordinary IDR input survives
review, explicit confirmation, HTTP serialization and list reload; rejected input
can be corrected; uncertain writes retain the original operation/key.

## Cause and changes

- The schedule form sent raw amounts (`600000`, `600.000`) while the existing
  backend `Money` contract requires decimal strings with exactly two fractional
  digits. Reuse `projectionMoneyInput` to normalize exact textual input before
  review and send (`600000.00`); grouped Indonesian fractions are supported too.
  No floating-point conversion or financial-domain calculation was added.
- Check positive amount, first/end date order, required source and existing
  category/source/uncertainty length limits before review. Invalid input remains
  editable and cannot reach confirmation or a write.
- A definite HTTP 422 rejection now retains form values for correction and a
  fresh review/key. Revision/authentication failures still invalidate the review;
  uncertain responses retain the same operation/key for retry.
- Remove obsolete To Be Soon labels on the schedule page and profile entry.
  Explain the empty schedule state and keep schedule/transaction distinction.
- Scroll to the beginning when opening a schedule/occurrence form or review.
  The new HTTP-flow test exposed that editing a card lower in the list left the
  first form fields outside the viewport.

Implementation: `mobile/lib/features/planning/planning_screen.dart`,
`mobile/lib/features/ledger/ledger_screen.dart`.
Regression tests: `mobile/test/planning_test.dart`.

## Verification

Flutter 3.44.0 / Dart 3.12.0 on Windows. From `mobile`:

- `dart format lib/features/planning/planning_screen.dart lib/features/ledger/ledger_screen.dart test/planning_test.dart` PASS; followed by formatting the final planning-screen adjustment.
- `flutter test --no-pub test/planning_test.dart`: **14 PASS**. Includes three
  new profile-navigation > add > review > HTTP save > reload > edit cases for
  `600000`, `600.000`, `600.000,50`. The mock HTTP boundary rejects a noncanonical
  amount and returns updated schedule/revision data for reload. This verifies
  client serialization/response handling, not a running database/backend.
- New invalid-input and definite-rejection correction tests PASS. Existing
  duplicate-tap/uncertain-key retry, revision-conflict, account-switch and
  conditional-projection tests PASS.
- `flutter analyze --no-pub`: **No issues found** (whole mobile project).
- `flutter test --no-pub`: **138 PASS**, including the final form-scroll change.
- From the repository root, `python scripts/check_prep.py --workspace`: PASS
  (37 paths/local links and synthetic references; preparation integrity only).
- `git diff --check`: PASS.

No dependencies, API contract, migrations or financial policy changed. No live
provider calls, account data changes, backend rollout, APK rebuild, installation
or physical-device acceptance were performed.

Next slice: rebuild the Android APK with the existing approved release setup and
verify schedule creation/edit against the hosted backend on a physical device.
