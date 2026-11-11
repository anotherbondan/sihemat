> Arsip historis: berlaku pada tanggal/checkout pemeriksaan; bukan instruksi aktif. Lihat [STATUS](../STATUS.md).

# shadcn UI adoption, 3 November 2026

User request: use shadcn_flutter and its default colors, superseding the prior
white/brick-red palette. Scope: shared theme/surfaces and the main four-tab UI.
Acceptance: real package components are visible, package resolution is locked,
phone layout stays readable and existing financial/account confirmations pass.

Implementation:
- Pin shadcn_flutter0.0.53 and its resolved dependencies. Attempting0.0.55 was
  rejected by pub because0.0.54+ needs Dart3.13; the installed/pinned SDK is
  Flutter3.44.0/Dart3.12.0. No SDK upgrade or dependency override was introduced.
- lib/ui/theme.dart provides light Zinc/Geist and a ShadcnLayer around the existing
  app navigator. Material controls receive the same color/font/border tokens.
- lib/ui/panels.dart renders real shadcn Card and PrimaryButton through UiSurface,
  UiPanel and UiButton. These are used by Beranda, transaction cards/forms,
  assistant messages/drafts/composer and projection/simulation panels/actions.
- Neutral utility-screen colors replace older cream/burgundy literals. Existing
  native text fields, pickers, menus and bottom navigation remain; full replacement
  of every Material control is not claimed.
- Inspection found narrow monetary labels wrapping at their decimal suffix. Flow
  amounts now scale down within compact cards, with large-text stacking preserved;
  transaction amounts stack on narrow rows. Backend date-only dashboard periods
  now format as calendar dates, while older offset-timestamp fixtures still work.
- DesignLedgerRepository supplies static synthetic chart points and complete
  projection display fields for preview. This does not calculate real forecasts.
- tool/capture_ui_preview.dart loads actual Geist/Material icon fonts, renders
  synthetic390x844 views and saves PNGs under root tmp. No backend/account calls.

Checks actually run from mobile:
- `flutter pub get --enforce-lockfile`: PASS.
- `dart format --output=none --set-exit-if-changed lib test integration_test tool`:
  PASS,51 files,0 changed.
- `flutter analyze --no-pub`: PASS, no issues.
- `flutter test --no-pub --reporter expanded`: PASS,101 tests. Existing ownership,
  account switch, stale data, duplicate/retry, confirmation, negative amounts,
  push-off and small-phone checks pass. A new test covers backend date-only periods.
  Two disabled-action tests now inspect UiButton rather than FilledButton; their
  callback assertions remain. Captured run: tmp/shadcn-final-tests.log.
- `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`: PASS,
  all four views captured and visually inspected. Initial capture required running
  font/image I/O outside fake test time; final captures load fonts/icons correctly.
- `git diff --check`: PASS. Preparation integrity is checked separately.

Preview artifacts: tmp/shadcn-beranda.png, shadcn-transaksi.png,
shadcn-asisten.png and shadcn-proyeksi.png (synthetic data). Not device screenshots.
No APK build/installation, hosted CI run, backend deployment or paid provider call.
Next slice: inspect keyboard/TalkBack and pickers on Android, then rebuild the APK.

References verified during integration: [published0.0.53 package](https://pub.dev/packages/shadcn_flutter/versions/0.0.53),
[current package interoperability guide](https://pub.dev/packages/shadcn_flutter).
The downloaded0.0.53 library source was used for its version-specific ShadcnLayer,
ThemeData, Card and PrimaryButton APIs; newer0.0.55 examples were not assumed valid.

## Primary-color follow-up

User requested the previous brick-red primary after inspecting Zinc. theme.dart
now derives one shared scheme from lightZinc, overriding primary and ring with
#A34832. Both native controls and shadcn components consume it; neutral colors,
typography, layout and callbacks remain the same. The new phone preview command
renders all four synthetic screens again; output paths are unchanged. No new
behavior tests were introduced for this color-only adjustment. Earlier101-test
suite evidence above is from the adoption slice, not a rerun for this follow-up.

Follow-up checks: formatter PASS (51 files,0 changes); `flutter analyze --no-pub`
PASS; `flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded`
PASS (one capture test, four screens), updated Beranda visually verified;
`git diff --check` PASS. No APK rebuild.

## Full screenshot request

Expanded capture tool to12 views: Beranda, Transaksi, Asisten, Proyeksi, Profil,
Saldo awal, Jadwal, Tambah transaksi, Login, Persetujuan, Koneksi and Peringatan.
All use synthetic repositories; consent
copy explicitly states it is a UI example, not an actual participant notice.
Filled the missing allocated='0.00' in the design-only occurrence fixture so the
Jadwal preview can render. No live data or application financial rules changed.
`flutter test --no-pub tool/capture_ui_preview.dart --reporter expanded` PASS,
one capture test for12 screens. The first attempt exposed that missing fixture
field and stopped; the complete rerun passes. Screenshots are current viewport
captures rather than every scroll position/modal/error state. ZIP:
tmp/hebat-ui-screenshots-2026-11-03.zip. No APK build/device capture.
