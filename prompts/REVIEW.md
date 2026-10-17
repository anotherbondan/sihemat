# Prompt review sebelum merge

Review diff aktual terhadap AGENTS, requirement IDs dan rules yang relevan.
Cari bug concrete dengan trigger dan akibat, terutama owner isolation, Decimal,
confirmation/revision/idempotency, forecast double counting, simulation mutation,
worker retries, push disabled, deletion resurrection dan secret/raw payload leaks.
Jangan mengarang coverage atau hasil test; jalankan checks relevan bila tersedia.

Return findings dahulu dengan severity dan file/location, lalu checks run/unrun,
open decisions dan risiko sisa. Jika tidak ada finding, katakan itu beserta batas
pemeriksaan. Tidak mengubah source pada review-only task; perbaikan dilakukan
setelah scope task mengizinkan. Jangan mengklaim semua requirement fulfilled dari
satu green job preparation atau hanya screenshot UI.
