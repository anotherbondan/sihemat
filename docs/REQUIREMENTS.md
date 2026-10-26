# Kebutuhan dan acceptance criteria

Status sumber: R adalah kebutuhan laporan; E adalah engineering default dalam
DECISIONS. Semua baris adalah target, belum menyatakan sudah diimplementasikan.

| ID | Kebutuhan | Acceptance criteria | Slice |
| --- | --- | --- | --- |
| R01 | Akun dan isolasi | Dua akun tidak dapat membaca/mengubah transaksi, draft, chat, proyeksi, warning atau token satu sama lain | M1 |
| R02 | Onboarding ringan | Field minimum PRODUCT tersedia bertahap; opsional bisa dilewati; data belum lengkap diberi status, tidak diisi AI diam-diam | M2 |
| R03 | Manual ledger | Nominal/arah/waktu tervalidasi; saldo berasal dari confirmed ledger dan opening anchor; edit/delete menghitung ulang | M2 |
| R04 | Teks ke draft | Input ambigu meminta klarifikasi; hasil benar baru menjadi ledger setelah explicit confirm; manual tetap ada | M3 |
| R05 | Suara berlapis | Transcript dapat diedit sebelum Send; interpretasi tidak dimulai otomatis; draft masih perlu confirm; audio tidak disimpan permanen | M6 |
| R06 | Kategori dan wajib/fleksibel | Bisa dikoreksi pengguna; penandaan AI tidak otomatis aktif atau menentukan kebutuhan dapat dipotong | M3 |
| R07 | Dasbor/insight | Total periode/kategori direkonsiliasi dengan ledger; AI menggunakan angka backend, tidak menghitung ulang | M2/M3 |
| R08 | Proyeksi bersyarat | Horizon 30 hari/3/6/12 bulan, tanggal acuan dan asumsi terlihat; receipt yang direalisasikan tidak dihitung dua kali | M4 |
| R09 | Simulasi | Pembelian 500000 dan pengurangan bulanan 200000 mengubah skenario saja; ledger/baseline identik sebelum/sesudah | M4 |
| R10 | Batas aman | Pengguna menetapkan/mengonfirmasi; AI hanya menyarankan; threshold bukan standar universal | M2/M4 |
| R11 | Current/forecast warning | Saldo atau proyeksi 30 hari di bawah batas memicu warning backend; tetap ada saat LLM/push gagal | M5 |
| R12 | Perubahan arus kas | Usulan estimasi perlu confirm; confirmed change creates new 30-day shortfall or earlier first date at identical as_of/threshold; complete before/after forecasts per D07 | M4/M5 |
| R13 | Push opsional | Denied saat onboarding dan revoked setelahnya tidak memblokir fitur; refresh izin saat resume; warning in-app tetap ada | M5 |
| R14 | Riwayat backend | Owner-only; konteks relevan; chat lama tidak menimpa data baru; hapus chat tidak menghapus ledger | M3 |
| R15 | Data/retensi | Tanpa kredensial bank/audio permanen; penghapusan operasional <=30 hari setelah riset dinyatakan selesai mencakup backup tim | M6/M7 |
| R16 | Reproduksi evaluasi | Model/config/prompt/rule version dan request metadata tercatat tanpa raw financial payload di log teknis | M6/M7 |
| E01 | Retry aman | Same key+body menghasilkan satu commit; changed body+same key konflik; duplicate worker tidak menggandakan warning/push request | M2/M5 |
| E02 | Nominal/waktu exact | Decimal strings dan timezone eksplisit; fixture golden dan boundary tests lulus | M2/M4 |
| E03 | Failures | LLM down -> manual; FCM down -> warning tersimpan; stale confirmation -> conflict; tidak ada pesan sukses palsu | M3/M5 |

M2 status: R02 partial (opening anchor/optional safe balance implemented; schedules
and warning preferences pending M4/M5). R03 and dashboard portion of R07 have local
verification in M2_RESULTS; assistant insight/classification remain later.
M4 local status: confirmed schedules/allocations, R08/R09 and pure R12 comparison
are verified in M4_RESULTS. R02 remains partial until M5 warning preferences;
warning persistence/push and participant readiness are not established.
M3 local fake status: R04/R06/R14 workflows and deterministic R07 insight are
verified in M3_RESULTS. General NLP/model accuracy and live R16 evidence remain M6.

Pemetaan UAT laporan: catat freelance 500000 -> R04; ringkasan bulanan -> R07;
pola kategori -> R07; proyeksi bulan berikutnya -> R08; pembelian 500000 dan
pengurangan 200000/bulan -> R09; push denied/revoked -> R13.
Pernyataan sukses UAT 'transaksi tersimpan' dibaca bersama syarat confirm di 2.1.3
serta 3.8.1, bukan izin menyimpan output LLM otomatis.
