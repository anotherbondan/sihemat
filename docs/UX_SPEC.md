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

The Android redesign uses a restrained warm palette: accent #633F36,
background #F5F1EA, surface #FCF9F4, ink #29251F, error #AA332B.
These are engineering design choices, not research findings. Verify contrast in
the actual theme before release. Spacing
4/8/16/24/32 dp, card radius 16 dp. Body 16 sp, labels 14 sp, heading 24 sp,
balance 32 sp; support system scaling without clipping. Minimum interactive
target 48 dp. Visible labels and semantic descriptions, logical focus order,
TalkBack checks, chart table alternative. Never communicate risk by color alone.
Format server money strings for Indonesian display without recalculating balances.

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
