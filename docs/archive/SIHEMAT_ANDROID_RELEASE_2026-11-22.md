# Rilis Android SIHEMAT, 22 Nov 2026

Branch `chore/sihemat-rebrand` berasal dari `main` (`1335617`) sesuai pilihan
pengguna. Build ini tidak mencakup perubahan UI dari APK 18 Nov. Nama tampilan
baru berlaku pada login, launcher, notifikasi Android dan metadata iOS/web/Windows.
ID paket dan versi persetujuan peserta tetap sama.

`flutter build apk --debug --no-pub` PASS. Build release memakai JDK 21 dan
perintah berikut dari root. Pemeriksaan lockfile, `flutter analyze`, dan
`flutter test` di dalam script lulus, termasuk tes login 320 px pada skala teks 2×.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -ConfigPath tmp/mobile-release.json -BuildNumber 8 -SplitPerAbi
```

`apksigner verify --print-certs` lulus untuk semua APK. SHA-256 sertifikat cocok
dengan signer sebelumnya (`46cc7743f29b330efc8f447526cb4e696aab5e57d73c84079d24eef8429a10b1`).
`aapt dump badging` memverifikasi label `SIHEMAT`, paket `id.ac.ui.hebat`, versi
`0.1.2`, ABI dan kode versi. Label APK debug, metadata sumber iOS/web/Windows, dan
`git diff --check` juga lulus.

| ABI | Kode versi | SHA-256 APK |
| --- | --- | --- |
| arm64-v8a | 2008 | `5130983285E59F7B9F4B8B35D05DF9390F3CC7FB63C26E06E585ADEFEB1F2C6E` |
| armeabi-v7a | 1008 | `C42AE3BBDFC1EB235583A7A8C17301B65347F151DE6104F7A3F1D29A425648D4` |
| x86_64 | 4008 | `C3ED4C29332A3D7D467EC0ED068A69E08ED2EAEE89824F2F2DFE8110072C4652` |

APK di `mobile/build/app/outputs/flutter-apk/`. Peringatan kompatibilitas Gradle,
AGP, dan Kotlin masih muncul. Instalasi perangkat, UAT, dan build iOS belum diuji.
Langkah berikutnya adalah menguji update langsung dari APK sebelumnya di Android.
