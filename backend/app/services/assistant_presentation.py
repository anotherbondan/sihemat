"""Display-only chat structure from confirmed backend snapshots, never model prose."""

from zoneinfo import ZoneInfo

from app.services.assistant_queries import month_end, rupiah

MONTHS = (
    "Januari",
    "Februari",
    "Maret",
    "April",
    "Mei",
    "Juni",
    "Juli",
    "Agustus",
    "September",
    "Oktober",
    "November",
    "Desember",
)


def day_label(value):
    return f"{value.day} {MONTHS[value.month - 1]} {value.year}" if value else "Belum tersedia"


def money_label(value):
    # Text formatting only. Preserve every nonzero fractional digit and the sign.
    text = rupiah(value).removesuffix(",00")
    return text.replace("Rp-", "-Rp", 1)


def row(label, *values):
    return {"label": label, "values": list(values)}


def base(kind, title, columns, now, timezone):
    local = now.astimezone(ZoneInfo(timezone))
    return {
        "schema_version": "1",
        "kind": kind,
        "title": title,
        "subtitle": "",
        "status": "recorded",
        "columns": columns,
        "rows": [],
        "explanation": "",
        "next_step": "",
        "assumptions": [],
        "basis": f"Acuan {day_label(local)}, {local:%H.%M} ({timezone}).",
        "notice": "Data terkonfirmasi saat pertanyaan dikirim.",
    }


def summary(result, now, timezone, *, categories=False, period=False):
    view = base(
        "categories" if categories else "summary",
        "Pengeluaran terbesar bulan ini" if categories else "Ringkasan keuangan bulan ini",
        ["Jumlah"],
        now,
        timezone,
    )
    view["subtitle"] = f"{day_label(result.period_start)}–{day_label(result.period_end)}"
    if period:
        view["title"] = "Ringkasan keuangan periode ini"
    if categories:
        # Reuse the same exact ordering as the existing authoritative answer.
        from decimal import Decimal

        ranked = sorted(
            (c for c in result.categories if Decimal(c.expense) > 0),
            key=lambda c: (-Decimal(c.expense), c.category or ""),
        )
        view["rows"] = [
            row(c.category or "Tanpa kategori", money_label(c.expense)) for c in ranked[:5]
        ]
        view["explanation"] = (
            "Hingga lima kategori dengan pengeluaran tercatat terbesar. "
            "Nilai yang sama memiliki peringkat yang sama."
            if ranked
            else "Belum ada pengeluaran tercatat dalam periode ini."
        )
    else:
        view["rows"] = [
            row("Saldo tercatat", money_label(result.recorded_balance)),
            row("Pemasukan periode ini", money_label(result.income)),
            row("Pengeluaran periode ini", money_label(result.expense)),
        ]
        view["explanation"] = "Ringkasan ini menggunakan transaksi yang sudah Anda konfirmasi."
    if result.partial_coverage:
        view["status"] = "needs_review"
        view["explanation"] += " Data hanya tersedia sejak saldo awal, bukan seluruh periode."
    view["assumptions"] = ["Transaksi yang dihapus tidak dihitung."]
    return view


def breach_label(projection):
    if projection.status != "complete":
        return "Belum dapat dinilai"
    if projection.safe_balance is None:
        return "Batas belum diatur"
    if projection.forecast_below_safe is False:
        return "Tidak terjadi"
    return day_label(projection.first_below_safe)


def projection(result, *, baseline=None, assumption=None, comparison_columns=None):
    simulation = baseline is not None
    view = base(
        "simulation" if simulation else "projection",
        "",
        (comparison_columns or ["Tanpa perubahan", "Skenario"]) if simulation else ["Perkiraan"],
        result.as_of,
        result.timezone,
    )
    view["subtitle"] = f"Perkiraan sampai {day_label(result.ends_on)}."
    view["status"] = result.status
    if result.status != "complete":
        view["title"] = "Data belum cukup untuk menilai perkiraan ini."
        view["explanation"] = (
            "Cakupan jadwal belum lengkap, ada rincian yang belum diketahui, "
            "atau jadwal jatuh tempo perlu ditinjau. Angka di bawah masih bersyarat."
        )
        view["next_step"] = "Lengkapi atau tinjau jadwal di Proyeksi, lalu kirim pertanyaan lagi."
        if result.current_below_safe:
            view["explanation"] += (
                f" Saldo tercatat {money_label(result.recorded_balance)} sudah di bawah "
                f"batas aman Anda, {money_label(result.safe_balance)}."
            )
    elif result.safe_balance is None:
        view["title"] = "Batas aman belum ditetapkan."
        view["explanation"] = (
            "Perkiraan saldo tersedia, tetapi belum dapat dibandingkan dengan batas aman Anda."
        )
        view["next_step"] = (
            "Tetapkan batas aman jika ingin menilai perkiraan terhadap batas tersebut."
        )
    elif result.current_below_safe:
        view["title"] = "Saldo tercatat sudah di bawah batas aman."
        view["explanation"] = (
            f"Saldo tercatat {money_label(result.recorded_balance)} berada di bawah "
            f"batas aman Anda, {money_label(result.safe_balance)}. "
            "Perkiraan masa depan tetap bergantung pada jadwal terkonfirmasi."
        )
        view["next_step"] = "Tinjau saldo tercatat dan jadwal pengeluaran terdekat."
    elif result.forecast_below_safe:
        view["title"] = (
            "Rencana ini membuat perkiraan saldo di bawah batas aman."
            if simulation and baseline.forecast_below_safe is False
            else "Perkiraan saldo berada di bawah batas aman."
        )
        view["explanation"] = (
            f"Saldo terendah diperkirakan {money_label(result.minimum_balance)} "
            f"pada {day_label(result.minimum_on)}. "
            f"Batas aman Anda {money_label(result.safe_balance)}."
        )
        view["next_step"] = (
            f"Tinjau pengeluaran menjelang {day_label(result.first_below_safe)} "
            "atau coba simulasi rencana lain."
        )
    else:
        view["title"] = "Perkiraan saldo tidak di bawah batas aman."
        view["explanation"] = (
            f"Saldo terendah diperkirakan {money_label(result.minimum_balance)}; "
            f"batas aman Anda {money_label(result.safe_balance)}. "
            "Hasil ini bersyarat pada jadwal terkonfirmasi, bukan jaminan."
        )
        view["next_step"] = (
            "Perbarui jadwal jika jumlah atau waktu pemasukan dan pengeluaran berubah."
        )
    projections = [baseline, result] if simulation else [result]
    view["rows"] = [
        row("Saldo akhir periode", *(money_label(p.ending_balance) for p in projections)),
        row("Saldo terendah", *(money_label(p.minimum_balance) for p in projections)),
        row("Tanggal saldo terendah", *(day_label(p.minimum_on) for p in projections)),
        row("Mulai di bawah batas aman", *(breach_label(p) for p in projections)),
    ]
    # Month-end values already exist in the deterministic daily snapshots. Do
    # not hide requested intermediate calendar months or duplicate the end row.
    for point in result.timeline:
        if point.on == month_end(point.on) and point.on < result.ends_on:
            values = []
            for p in projections:
                matching = next((d for d in p.timeline if d.on == point.on), None)
                values.append(money_label(matching.balance) if matching else "Belum tersedia")
            view["rows"].append(row(f"Akhir {MONTHS[point.on.month - 1]} {point.on.year}", *values))
    view["assumptions"] = [
        "Hanya jadwal terkonfirmasi dan sisa setelah realisasi yang digunakan.",
        "Perkiraan memakai net harian, bukan jaminan saldo sepanjang hari.",
        "Pengeluaran atau pemasukan di luar jadwal dapat mengubah hasil.",
    ]
    if assumption:
        view["assumptions"].insert(0, assumption)
    if result.unresolved:
        view["assumptions"].append(
            "Jadwal jatuh tempo belum dianggap terealisasi; tinjau di Proyeksi."
        )
    view["notice"] = (
        "Simulasi sementara; transaksi dan jadwal tidak berubah."
        if simulation
        else "Perkiraan bersyarat, bukan jaminan kecukupan uang."
    )
    return view
