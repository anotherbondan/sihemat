# Typography/chat release — 12 November 2026

User mengotorisasi perbaikan tipografi/chat sampai CLI deploy dan signed split APK.
Perubahan sebelumnya dipertahankan. Source checkout HEAD saat rollout akhir:
96f72701814e8e8156fe894f3322b705812556fe plus working-tree changes; tidak membuat
commit/merge otomatis. Diff code lokal tersimpan ignored di tmp/combined-source-final.diff,
SHA256 5F15D3D90CAFD0689EDE0577410924911DF11B503A9F2D1DB4DFA8C30B6B2118.

## Perubahan

Shared Geist text theme: headline32/page24/AppBar20/section18/body16/label14/
metadata12, heading/body line height 1.3/1.5. Mengganti ukuran ad hoc, memperkecil
penekanan UID, memperbaiki wrapping profil, menghapus scaleDown untuk nominal
dashboard/transaksi. Kartu dashboard bertumpuk pada width <480. Label grafik
memakai TextScaler dan tinggi grafik menyesuaikan. Tidak mengubah kalkulasi.

Chat: judul Markdown bertingkat 20/18/16; rincian bulanan, dasar perhitungan dan
evidence tambahan dapat dibuka. Empat baris proyeksi/simulasi utama tetap terlihat;
monthly rows terpisah. Klarifikasi jadwal berupa daftar dan instruksi singkat;
fallback outage tidak menduplikasi arahan manual. Riwayat plain tidak diringkas.
Perbaikan periode/tanggal sebelumnya ikut dirilis. Tidak ada dependency, schema,
provider, auth atau financial policy baru.

## Checks aktual

- Backend `.venv/Scripts/python.exe -m pytest -q`: 311 passed, 75 DB/auth-emulator
  skipped. `-m ruff check .`, `-m ruff format --check .`,
  `-m app.export_openapi --check`: PASS.
- `-m app.evaluation.llm_eval`: 10 synthetic FakeLlm cases PASS, tanpa live calls.
- Mobile `flutter test`: 169 passed pada release script final.
- `flutter analyze`: No issues found pada release script final.
- `dart format --output=none --set-exit-if-changed lib test integration_test`:
  PASS sebelum penambahan skenario matrix akhir; file matrix akhir diformat.
- `flutter test test/typography_matrix_test.dart --dart-define=CHAT_CAPTURE_DIR=C:/Users/anand/CSUI/PROJECTS/HEBAT/tmp/typography-release`:
  PASS; 72 capture di ignored tmp untuk 12 screen states x 3 widths (320/390/600)
  x 2 text scales (1/2). Font Geist dan MaterialIcons aktual dimuat di tes,
  bukan Ahem. Includes login/consent/onboarding/profile/report/dashboard/schedules/
  calculated forecast/warnings/assistant/reply/review. Representative captures
  diperiksa visual; matrix seluruhnya tidak overflow.
- Pemeriksaan rilis menemukan dan memperbaiki overflow status profil, serta
  wrapping kartu beranda. Tes fixture memakai parent Material sesuai aplikasi.
- `git diff --check`: PASS.

## Railway

Existing hebat-uat/production; Beat dihentikan sebelum API, kemudian worker,
terakhir satu Beat. Tidak mengubah runtime variables/source GitHub atau DB schema.

| Service | Deployment | Final status |
| --- | --- | --- |
| API | 8dc477d2-c4d5-4ff2-a15e-15031bc96ebc | SUCCESS, 1 RUNNING |
| Worker | be557588-fb32-4d9b-80ff-425feeed8ed4 | SUCCESS, 1 RUNNING |
| Beat | 9e6d5ec1-7a49-42bd-977a-15f4c1980f73 | SUCCESS, 1 RUNNING |

`up --service ROLE --environment production --ci` memakai cached CLI5.71.0.
`scripts/smoke_deployment.py --base-url https://api-production-fc736.up.railway.app`:
PASS liveness/readiness/profile-auth/ledger-auth sebelum worker dan setelah rollout.
Read-only full hosted OpenAPI JSON equality: PASS. Celery inspect ping via SSH:
pong, one node online. Tidak menguji warning jobs atau push delivery.

Upload archive hashes berbeda karena perubahan mobile/test selama rollout; ketiga
runtime memuat source backend yang sama, dibuktikan SSH sha256sum terhadap file
assistant.py, assistant_queries.py, assistant_presentation.py; semuanya cocok lokal:

- 470bae5aff72a5c1bea1b9ce4db21d3360b1f04f1ea438c6c56eb13aa496ecce
- 4e07476f611c921d94487418c1979e516c7400d6107ac39df1123022de1021e4
- dad1f7fe577398aa3b692506808b5bd0f1c45fad21e5678eafcdc0a66a4e2a76

## Android dan batas

Release script mendukung BuildNumber/SplitPerAbi dengan validasi konfigurasi/signing
yang sama. Config public tmp/mobile-release.json; keystore tetap privat.
Build memakai JDK21, versionName0.1.2 dan base build5. Percobaan awal build gagal
karena GeneratedPluginRegistrant memuat integration_test setelah test capture
berjalan paralel; final retry menserialkan seluruh Flutter checks/build.

Final command dari root:
`powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json -BuildNumber 5 -SplitPerAbi`
dengan process-local GRADLE_OPTS menunjuk JDK21. PASS assembleRelease 84.8 detik,
dependencies locked/analyzer/169 Flutter tests PASS pada run final yang sama.
Artifacts di mobile/build/app/outputs/flutter-apk:

| APK | Actual code | SHA256 |
| --- | --- | --- |
| app-arm64-v8a-release.apk | 2005 | 8E2E93E18CEB9C73FFA66EC9EB4B0A2E98091FD9C5FBCCAF2892F68BA59D7C6F |
| app-armeabi-v7a-release.apk | 1005 | 8ECA00BA6C64E69EFD36A0339B16B02F2902BF73CBE3A20953F5C87CA078FFA9 |
| app-x86_64-release.apk | 4005 | 5BE8BEE812450E37E5FA91BA64E2A29962B7A3A9292761A75574247CF8B37771 |

`apksigner verify --print-certs` PASS untuk ketiganya; SHA256 sertifikat sama
dengan ARM64 sebelumnya: 46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1.
`aapt dump badging` membuktikan id.ac.ui.hebat/versionName0.1.2 dan ABI/code di atas.
ARM64 utama sekitar20.3 MB. Universal APK lama tidak termasuk hasil run ini.

Tidak menjalankan instalasi/UAT fisik, Google login nyata, live provider eval,
backup/restore atau DB integration. Peringatan Gradle/AGP/Kotlin mengenai dukungan
SDK mendatang dicatat; tidak melakukan upgrade toolchain pada slice ini.
Langkah berikutnya: instal ARM64 dan verifikasi login, chat, text scale serta push
off pada perangkat nyata. Tidak mengklaim production-ready atau research success.
