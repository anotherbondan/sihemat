> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# Projection and transaction review redesign, 11 November 2026

## Scope and acceptance

The user approved the two interactive projection/review mockups. Implement their
presentation in Flutter, using existing authenticated backend snapshots and
confirmation routes. Keep exact money, conditional risk, explicit classification
review, separate final confirmation, unknown-result retry identity and account
isolation. Preserve earlier schedule, assistant, monthly transaction and warning
work already present in this checkout.

## Changed behavior

- `mobile/lib/features/planning/planning_screen.dart`: persistent Proyeksi/Jadwal
  tabs and four directly selectable calendar horizons. Selecting a period requests
  a new backend projection; the first screen also retains Hitung proyeksi. Old
  results are hidden during calculation, refresh and failures. Simulation inputs
  remain collapsed until needed; purchase and selected monthly reduction remain
  available. Cancel restores the returned baseline without any API write.
- New `projection_summary.dart`: status before chart, exact selected daily balance,
  minimum/date and safe threshold/first breach. Missing coverage or threshold never
  becomes an all-clear conclusion. No forecast, risk or delta is calculated here.
- `projection_chart.dart`: compact future view with daily steps and a shared-scale
  baseline/scenario comparison. Baseline values align by date, not record position;
  gaps remain gaps. Distinct gray solid and maroon dashed lines, legend, selected
  baseline marker/readout and existing tap/drag/keyboard/semantic navigation.
  BigInt normalization remains display geometry only. Historical view, zoom and
  explanatory chart controls remain under Riwayat dan proyeksi.
- `projection_details.dart`: separate Dasar perhitungan and Rincian tanggal
  disclosures. Exact daily table, assumptions, completeness issues, schedule
  context and unresolved-obligation review remain accessible.
- New `mobile/lib/features/ledger/transaction_review.dart`: shared manual/assistant
  review with centered amount/direction/note, separate date/time/category rows,
  visible classification and supplied income source, Ubah detail and collapsed
  additional details. Existing-transaction reviews correctly describe unsaved
  changes, rather than implying the existing transaction has no balance effect.
- `assistant_screen.dart`: remove the repeated draft metadata wall from correction
  and review. Tinjau kembali updates only the advisory draft; Konfirmasi simpan
  remains a separate operation, disabled for unreviewed/incomplete/stale results
  and during unknown/busy states. Source disclosure is labeled Pesan Asisten:
  the draft's message_id links to the assistant reply, not the original user text.
  No unsupported original-message association is inferred from chat ordering.
- `ledger_screen.dart`: manual creates/edits reuse the same review presentation.
  Ubah detail releases the pending local body before correction and requests no
  write. Confirmation and unknown-save retry retain their existing operation keys.
  Delete/opening-anchor review paths retain their dedicated explanations.
- `ledger_repository.dart` and `projection_form.dart`: shared exact positive IDR
  input normalization accepts 30.000,50 and canonical 30000.50 without float or
  rounding. Assistant corrections use it; existing manual input rules are retained.

## Verification

Commands from `mobile` unless otherwise specified:

- `flutter test --no-pub --reporter expanded`: **164 passed**, exit 0.
  Full run log: `tmp/projection-review-flutter-tests.log` at repository root.
  Existing tests cover stale/retry/double-tap/account switching, push denial,
  provider failure and source/classification preservation. Selectors were updated
  for the chosen labels and separated review rows; assertions were retained.
- Final focused check after the source-disclosure label correction:
  `flutter test --no-pub test/projection_review_redesign_test.dart --reporter expanded`.
  **5 passed**, exit 0.
- `flutter analyze --no-pub`: **No issues found**, exit 0, final source.
- `flutter test --no-pub tool/capture_projection_review.dart --reporter expanded`:
  **1 passed**, synthetic data only. Inspected projection, comparison, transaction
  review and correction captures in `tmp/projection-review-redesign/`.
- New five focused tests exercise all four backend period requests, read-only
  simulation/cancellation, exact fractional correction and separate confirmation,
  unreviewed confirmation blocking, manual review/correction, and 320px/1.8x text
  with maximum exact money and missing time. Existing narrow projection tests pass.
- `git diff --check`: **PASS**, no whitespace errors.

## Limits and next slice

No backend/API contract/migration change in this slice, live provider call, account
data mutation, APK rebuild, deployment, physical Android test or iOS build. Existing
dirty backend files belong to earlier work. Integration-test selectors were aligned
but device integration tests were not run. Older dated capture tools are historical;
use `capture_projection_review.dart` for this layout.

Next: a separately requested APK rebuild and physical-phone acceptance of the two
screens, including native date/time pickers, larger text and keyboard behavior.
