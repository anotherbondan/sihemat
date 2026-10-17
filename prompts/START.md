# Prompt awal - salin ke Codex pada root repo

Baca AGENTS.md, docs/STATUS.md dan milestone M0 di docs/IMPLEMENTATION_PLAN.md.
Periksa struktur repo, git status, toolchain dan scoped instructions yang relevan.
Paket ini adalah persiapan; jangan menganggap aplikasi atau tests sudah ada.

Kerjakan M0 saja sampai hasilnya dapat direview: selaraskan paths, scaffold minimal
FastAPI dan Flutter bila belum ada, pilih dependency kompatibel dan lockfiles,
health smoke, fake adapter seams, lint/tests nyata dan setup commands. Pertahankan
berkas yang sudah ada. Jangan mengimplementasikan seluruh produk, memanggil paid
providers, memilih model final, mengubah global Codex config atau melakukan deploy.

Gunakan default teknik yang terdokumentasi untuk keputusan rutin, catat alasan,
dan lanjutkan tanpa meminta persetujuan untuk setiap file. Jika environment tidak
mendukung Flutter/iOS/Docker, selesaikan bagian independen dan laporkan checks yang
terblokir secara tepat. Update STATUS dan QUALITY. Akhiri dengan behavior yang
berubah, exact checks beserta hasil, keterbatasan, dan satu slice berikutnya.
