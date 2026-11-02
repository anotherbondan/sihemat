# UX Android pilot — specification v0.1

Status: implementation target, not tested UI. Owner: Flutter developer; backend
reviews numerical states. Material 3, Bahasa Indonesia, Android first. Requirements
and financial meaning remain in [PRODUCT](PRODUCT.md), [API](API.md) and
[FINANCIAL_RULES](FINANCIAL_RULES.md).

## Navigation and screen map

Login Google -> disclosure/consent -> onboarding -> main shell. Bottom navigation:
Beranda, Transaksi, Asisten, Proyeksi. Profile menu: pengaturan, peringatan,
privasi/persetujuan, hapus akun, keluar. Warning cards link to the warning list.
Deep links require authentication and reload owner-scoped details from the API.

| Screen | Content and primary action |
| --- | --- |
| Masuk | Project purpose, privacy disclosure, Masuk dengan Google; cancelled login stays here |
| Persetujuan | Versioned study/provider disclosure, acknowledgement; no prechecked agreement |
| Onboarding | Saldo dan waktu acuan; pemasukan/pengeluaran terjadwal and uncertainty; batas aman; optional push; review -> Konfirmasi data awal |
| Beranda | Saldo tercatat, period totals/category summary, as_of, warnings, Tambah transaksi |
| Transaksi | Paginated/filterable list -> detail -> edit/delete; manual form and review |
| Asisten | Account history, text Send, voice record, editable transcript, draft cards, clarification and review |
| Proyeksi | 30 hari/3 bulan/6 bulan/12 bulan, baseline assumptions, completeness, timeline/table; Simulasi |
| Simulasi | Explicit purchase or selected expense reduction, baseline/scenario comparison; separate assumption proposal confirmation |
| Peringatan | Current/forecast/deterioration episodes, timestamps, detail and preferences |
| Pengaturan | Timezone, threshold, schedules, push status, chat deletion, account deletion and logout |

## Wireframes (content order, not pixel-perfect assets)

```text
BERANDA                         ASISTEN
HEBAT                  [Profil] Percakapan               [Hapus]
Saldo tercatat Rp…              Draf belum tersimpan
Diperbarui … WIB                Masuk/Keluar · Rp… · tanggal/waktu
[Peringatan · Lihat detail]     Kategori · wajib/fleksibel · sumber
Pemasukan … | Pengeluaran …     [Periksa draf]
Ringkasan kategori              [Teks…] [Rekam] [Kirim]
[Tambah transaksi]              Transkrip: [teks editable]
Beranda Transaksi Asisten       [Batal] [Kirim transkrip]
Proyeksi

PROYEKSI                        PERIKSA TRANSAKSI
[30 hari][3][6][12 bulan]        Nominal · arah · waktu/timezone
Perkiraan berdasarkan asumsi    Kategori · klasifikasi · catatan
Data acuan … · revisi …         Jadwal/allocation jika dipilih
[Asumsi dan data perlu review]  Sumber/presisi tanggal terlihat
Grafik + tabel aksesibel        [Kembali edit] [Konfirmasi simpan]
[Simulasi]                      Sukses hanya setelah server commit
```

## Tokens and accessibility (engineering defaults)

Latest user direction (2026-11-02): white page backgrounds on every screen and
widget-like in-app cards; retain brick-red accents. This supersedes the earlier
cream direction and original green default. Material 3 implementation: primary
#A34832, surface #FFFFFF, on-surface #24282F, supporting text #646E7B, outlines
#E2E6EC. White app bars/navigation have no surface tint on scroll. Global cards use
white fill, a thin neutral outline, subtle shadow and 20 dp corners.
Error remains a distinct semantic role; verify contrast in the actual theme
before release. Spacing
4/8/16/24/32 dp. Body 16 sp, labels 14 sp, heading 24 sp,
balance 32 sp; support system scaling without clipping. Minimum interactive
target 48 dp. Visible labels and semantic descriptions, logical focus order,
TalkBack checks, chart table alternative. Never communicate risk by color alone.
Format server money strings for Indonesian display without recalculating balances.

### Login UI review, 2026-11-02

Implemented: cream/brick-red shared theme, grouped HEBAT/research identity,
"Kenali arus kasmu" heading, benefit copy, 52 dp Google button with official
bundled mark, inline unavailable/error/loading states, and a smaller connection
help action. Google sign-in uses a neutral button per its branding guidance:
https://developers.google.com/identity/branding-guidelines
The implementation does not enable login when configuration is missing.

Checks from `mobile`: `flutter analyze` (no issues), `flutter test` (43 pass),
`dart format --output=none --set-exit-if-changed lib/app.dart
lib/features/auth/auth_gate.dart test/auth_test.dart` (unchanged). Browser preview
via `flutter run -d web-server --web-hostname 127.0.0.1 --web-port 5174 --no-pub`;
visually inspected at 390x844, 320x640 and 1280x800. This preview is design evidence,
not a new supported web platform, native Android/iOS acceptance or live Google
verification. Exact shade/layout review remains with the user. Next UI slice:
inspect Beranda using synthetic authenticated data after login review.

2026-11-02 follow-up: login screenshot approved; user requests phone-only UI work.
Native Android Beranda review and proposed changes are in
[UI_REVIEW_2026-11-02](UI_REVIEW_2026-11-02.md). Its layout remains unchanged while
the user reviews the proposal. Web is no longer the UI acceptance surface.

The user then approved implementation. Beranda now follows the proposed hierarchy
and four-destination bottom navigation; Asisten/Proyeksi keep the bar while focused
forms/uncertain operations lock navigation. Warnings, profile and the ledger editor
remain focused pages. Return from a child refreshes the backend snapshot. Unset
and unknown safe-threshold states remain visible. Native screenshot and 49-test
evidence are recorded in the same review document. Indonesian/UTC date display has
an explicit UTC fallback for unsupported IANA zones; no device-timezone guessing.

2026-11-03: Transaksi, Asisten and Proyeksi implemented under explicit user
authorization. Transaksi uses left-aligned compact cards, exact formatted amounts,
localized dates, expandable detail and an Edit/Hapus menu. Add remains fixed above
navigation; stale metadata disables changes until reload. Asisten groups history,
message bubbles and draft/review panels; composition remains separate from the
scrolling history, and navigation hides while the phone keyboard is open.
Optional summary/history settings are collapsed. Proyeksi groups horizon/input,
conditional results and a collapsed simulation panel. Detailed basis/tables remain
available under Rincian dan asumsi. Unknown risk never implies an absent breach.
Native synthetic screenshots and 54-test evidence: [UI_RESULTS_2026-11-03](UI_RESULTS_2026-11-03.md).

## Confirmation and copy

Manual Save is a deliberate confirmed action after review. AI draft and proposed
assumption/classification remain editable and nonauthoritative until confirmation.
Show amount, income/expense, effective date/time/timezone, category, classification,
source and missing fields. Unresolved required fields disable confirm with a reason.
Reuse the operation key on double tap/network retry; do not regenerate on timeout.
Stale revision: reload and review again. Destructive actions show their scope.

Voice: optional microphone request -> recording with visible countdown (55 seconds)
-> stop -> editable transcript -> explicit Kirim -> AI draft -> review -> confirm.
Reaching the limit stops recording, never sends to the LLM. Audio cleanup covers
cancel/error/timeout/crash recovery. STT processing requires disclosed consent.

| State | Indonesian copy / behavior |
| --- | --- |
| Empty ledger | Belum ada transaksi. Tambah transaksi pertama. |
| Incomplete forecast | Data belum cukup. Periksa jadwal dan asumsi Anda. |
| Forecast label | Perkiraan berdasarkan asumsi yang Anda konfirmasi. |
| Draft | Draf belum tersimpan. Periksa sebelum konfirmasi. |
| Stale | Data telah berubah. Muat ulang dan periksa kembali. |
| Unknown write result | Status penyimpanan belum diketahui. Coba periksa lagi. Retry same key |
| Offline | Tidak terhubung. Data terakhir: …; no local success/offline write queue |
| AI/STT unavailable or cap reached | Asisten/suara sementara tidak tersedia. Gunakan teks atau input manual. |
| Push denied/revoked | Notifikasi perangkat nonaktif. Peringatan tetap tersedia di aplikasi. |
| Loading/error | Label progress, preserve form text, field errors nearby, Coba lagi |

Account switch/logout clears account caches, recorder/temp files and pending UI.
Account deletion explains included data; chat deletion says confirmed transactions
remain. Never display another account's cached screen during login transitions.

## UI acceptance

Flutter widget checks: navigation, loading/empty/error/retry/offline/stale, large
text, missing draft fields, transcript edit before Send, no commit before confirm,
double tap/retry, warnings with push off. Physical Android: Google sign-in with
release certificate, microphone deny/cancel, 55-second stop, permission revoke and
resume, TalkBack, installation/update. Evidence belongs in [QUALITY](QUALITY.md).
