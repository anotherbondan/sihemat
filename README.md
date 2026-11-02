# HEBAT - persiapan development dengan Codex

Paket ini menerjemahkan laporan kajian dan diagram 17 Oktober 2026 menjadi
konteks kerja agent yang ringkas, dapat ditelusuri, dan siap ditempatkan di repo.
M0-M6 local slices supply a FastAPI backend, authenticated owner profiles, an
exact ledger, schedules/projections/simulations, deterministic warnings, a fake
assistant flow, and Android voice transcription. Local Firebase/Android emulator
tests pass; live provider configuration, participant release, and several
acceptance gates remain pending. Check [STATUS](docs/STATUS.md) before claiming
any feature or environment is production-ready.

## Mulai dalam tiga langkah
1. Ekstrak ZIP. Untuk repo baru, gunakan isi folder ini sebagai root proyek.
   Untuk repo yang sudah ada, gabungkan berkas dengan meninjau diff; jangan
   menimpa AGENTS.md, .gitignore, CI atau struktur aplikasi yang sudah ada.
   Jika backend/mobile berada di jalur lain, pindahkan panduan scoped dan perbarui
   referensi path. Inisialisasi Git bila repo baru agar histori keputusan tercatat.
2. Jalankan `python3 scripts/check_prep.py` (Windows: `py -3 scripts/check_prep.py`).
   Ini hanya memeriksa integritas paket, tautan lokal dan aritmetika fixture.
3. Buka Codex dari root repo dan gunakan [prompt awal](prompts/START.md).
   M0 setup/run instructions: [backend](backend/README.md), [mobile](mobile/README.md).
   Consult [STATUS](docs/STATUS.md) and [M1 evidence](docs/M1_RESULTS.md) before M2.

## Preview UI Flutter sesuai prototype HTML

Desain visual Flutter mengikuti [HEBAT – Prototype Design.html](<HEBAT – Prototype Design.html>).
Prototype tersebut menjadi acuan warna, radius, tombol, spacing, navigasi, dan
layout mobile/laptop. Untuk membuka Flutter di laptop tanpa login atau backend,
jalankan dari root repo:

```powershell
.\run_flutter_design.ps1
```

Script ini menjalankan Chrome dengan `DESIGN_MODE=true` dan data sintetis lokal.
Mode tersebut hanya untuk preview UI; build normal tetap memakai autentikasi dan
repository HTTP. Input suara native tidak aktif di Chrome/Edge, hanya di Android.

Gunakan nama tepat `AGENTS.md`. Panduan root berlaku umum, sedangkan
[backend](backend/AGENTS.md) dan [mobile](mobile/AGENTS.md) berisi aturan setempat.
Instruksi root memerintahkan agent membaca panduan subtree sebelum mengeditnya.
Jangan menaruh rahasia atau PDF lengkap berisi identitas partisipan di instruksi.

## Peta berkas
| Berkas | Tujuan | Kapan dibaca |
| --- | --- | --- |
| [AGENTS.md](AGENTS.md) | Aturan agent dan invariants | Awal sesi |
| [STATUS](docs/STATUS.md) | Keadaan aktual dan handoff | Awal/akhir tugas |
| [PRODUCT](docs/PRODUCT.md) | Sasaran, alur, cakupan | Perubahan produk/UI |
| [REQUIREMENTS](docs/REQUIREMENTS.md) | Kebutuhan dan acceptance criteria | Memilih slice/review |
| [ARCHITECTURE](docs/ARCHITECTURE.md) | Batas komponen dan struktur target | Perubahan lintas komponen |
| [FINANCIAL_RULES](docs/FINANCIAL_RULES.md) | Uang, waktu, ledger dan proyeksi | Perubahan logika finansial |
| [API](docs/API.md) | Kontrak konseptual klien-backend | Perubahan API/model |
| [AI_POLICY](docs/AI_POLICY.md) | Validasi LLM, fallback, STT, anggaran | Perubahan AI |
| [SECURITY](docs/SECURITY.md) | Ownership, privasi, retensi, rahasia | Semua perubahan data |
| [DECISIONS](docs/DECISIONS.md) | Confirmed/default/open | Ada ketidakjelasan |
| [IMPLEMENTATION_PLAN](docs/IMPLEMENTATION_PLAN.md) | Slice M0-M7 dan hasil wajib | Memulai task |
| [QUALITY](docs/QUALITY.md) | Checks nyata yang perlu dibuat | Sebelum menyatakan selesai |
| [SOURCES](docs/SOURCES.md) | Asal kebutuhan dan batas klaim | Verifikasi konflik/sumber |
| [AGENT_WORKFLOW](docs/AGENT_WORKFLOW.md) | Penggunaan Codex yang efisien | Setup/kolaborasi |
| [UX_SPEC](docs/UX_SPEC.md) | Android screens, states, copy and accessibility | Flutter implementation |
| [TEAM_WORKFLOW](docs/TEAM_WORKFLOW.md) | Two-developer deadline, board and handoffs | Daily delivery |
| [RESEARCH_PROTOCOL](docs/RESEARCH_PROTOCOL.md) | Consent, seven-day study and research responsibilities | Before participants |
| [RUNBOOK](docs/RUNBOOK.md) | Operations, credentials, costs, release and cleanup | Setup/release |
| [Prompts](prompts/TASK.md) | Format tugas dan handoff | Setiap slice |

## Infra lokal opsional
`compose.yaml` hanya menyediakan PostgreSQL dan Redis. Ia belum menjalankan
FastAPI, worker atau Flutter. Docker Compose perlu tersedia di komputer developer.
Salin `.env.example` menjadi `.env`, isi password DB lokal, kemudian:

```sh
docker compose config --quiet
docker compose up -d db redis
docker compose ps
```

Port hanya di-bind ke loopback; Redis dan DB ini untuk development lokal.
Tag versi image adalah baseline usulan, bukan klaim versi terbaru; pin digest
setelah diverifikasi pada M0. Jangan memakai konfigurasi lokal ini di staging.
`docker compose down` menghentikan container; tidak perlu menghapus volume data.

## Yang sengaja tidak diasumsikan
User delivery plan confirms Firebase Google sign-in, Railway, OpenRouter
`google/gemini-2.5-flash-lite` (no automatic model/provider fallback) and Android
`SpeechRecognizer` for voice input. Android delivery target: 31 October 2026
23:59 WIB. Fake adapters remain
the development default; credentials, privacy settings, evaluation and release
evidence are still required. Flutter state choice remains an engineering decision.
See DECISIONS and TEAM_WORKFLOW; no application completion is implied.

Paket tidak mengubah konfigurasi global Codex, izin sandbox atau akun layanan.
Tidak ada MCP tambahan yang wajib untuk memulai. Dokumentasi resmi, Git, terminal,
fixture sintetis dan pemeriksaan yang benar sudah cukup untuk slice awal.
