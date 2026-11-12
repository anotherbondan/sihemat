"""Bounded Indonesian chat queries; deterministic reads, never financial commands."""

import re
from calendar import monthrange
from datetime import date, datetime, timedelta
from decimal import Decimal
from zoneinfo import ZoneInfo

from app.core.errors import ApiError
from app.integrations.indonesian import normalize
from app.services.ledger import reconcile
from app.services.planning_domain import SimulationInput, add_months, forecast


def display_literal(value):
    """Escape dynamic labels before embedding them in display Markdown."""
    return re.sub(r"([\\`*_{}\[\]()#+.!|>~-])", r"\\\1", value)


def route(text):
    text = normalize(text)
    if re.search(r"\b(belum|bukan|jangan|tidak jadi|gak jadi|nggak jadi|ga jadi)\b", text):
        return "clarify"
    hypothetical = bool(
        re.search(
            r"\b(kalau|kalo|jika|simulasi|seandainya|andai|misal|rencana)\b|ingin membeli|mau beli",
            text,
        )
    )
    if hypothetical:
        if re.search(r"\b(kurang\w*|mengurang\w*|pengurang\w*|ngurangin|hemat|menghemat)\b", text):
            return "reduction"
        if re.search(r"\b(beli|membeli|belanja|mengeluarkan|pengeluaran|jajan|ngopi)\b", text):
            return "purchase"
        return "clarify"
    if re.search(
        r"\b(catat|mencatat|catatkan|terima|menerima|bayar|membayar|dapet|dapat|jajan|ngopi)\b",
        text,
    ):
        if "?" in text and re.search(r"\b(saldo|proyeksi|cukup)\b", text):
            return "clarify"
        return "transaction"
    if re.search(
        r"\b(proyeksi|perkiraan|cukup|cukupkah|bertahan|risiko|likuiditas)\b"
        r"|bulan depan|akhir bulan|uang aman",
        text,
    ):
        return "projection"
    if re.search(
        r"paling banyak|terbesar|pola pengeluaran|kategori pengeluaran|\b(boros|bocor)\b", text
    ):
        return "categories"
    if re.search(
        r"\b(ringkasan|saldo)\b|kondisi keuangan|total pemasukan|total pengeluaran|"
        r"(?:duit|uang) (?:gue|gua|aku|saya) (?:sisa|tinggal)",
        text,
    ):
        return "summary"
    return "transaction"


def rupiah(value):
    return "Rp" + format(Decimal(value), ",.2f").replace(",", "_").replace(".", ",").replace(
        "_", "."
    )


def amount_in(text):
    # Dates and horizon counts are not money. Ungrouped decimals use comma in IDR.
    if re.search(r"[-−]\s*rp|rp\s*−", text.casefold()):
        return None
    pattern = r"(?:(rp)\s*)?(-?\d(?:[\d.,]*\d)?)\s*(ribu|rb|juta|jt)?"
    found = [m for m in re.finditer(pattern, text.casefold()) if m[1] or m[3]]
    if len(found) != 1:
        return None
    match = found[0]
    raw = match[2]
    if len(raw) > 26 or not re.fullmatch(r"-?(?:\d+|\d{1,3}(?:\.\d{3})+)(?:,\d{1,2})?", raw):
        return None
    value = Decimal(raw.replace(".", "").replace(",", "."))
    value *= {None: 1, "ribu": 1000, "rb": 1000, "juta": 1000000, "jt": 1000000}[match[3]]
    return format(value, ".2f") if 0 < value <= Decimal("999999999999999999.99") else None


def horizon_in(text):
    matches = re.findall(r"\b(\d+\s*hari|\d+\s*bulan|(?:satu|tiga|enam|dua belas)\s*bulan)\b", text)
    mapping = {
        "30hari": "30d",
        "3bulan": "3m",
        "tigabulan": "3m",
        "6bulan": "6m",
        "enambulan": "6m",
        "12bulan": "12m",
        "duabelasbulan": "12m",
    }
    return mapping.get(re.sub(r"\s+", "", matches[0])) if len(matches) == 1 else None


def purchase_date(text, today):
    dates = re.findall(r"\b\d{4}-\d{2}-\d{2}\b", text)
    if len(dates) == 1 and "besok" not in text:
        try:
            return date.fromisoformat(dates[0])
        except ValueError:
            return None
    if not dates and "besok" in text:
        return today + timedelta(days=1)
    return None


def month_end(day):
    return day.replace(day=monthrange(day.year, day.month)[1])


def projection_text(result, today):
    lines = [f"**Proyeksi bersyarat sampai {result.ends_on}: {rupiah(result.ending_balance)}.**"]
    for end in (
        month_end(add_months(today.replace(day=1), n))
        for n in range(13)
        if month_end(add_months(today.replace(day=1), n)) <= result.ends_on
    ):
        point = next((d for d in result.timeline if d.on == end), None)
        if point:
            lines.append(f"Saldo akhir {end}: {rupiah(point.balance)}.")
        elif end == today:
            lines.append(f"Saldo tercatat hari ini {end}: {rupiah(result.recorded_balance)}.")
    lines.append(f"**Saldo minimum: {rupiah(result.minimum_balance)} pada {result.minimum_on}.**")
    if result.status != "complete":
        lines.append(
            "Belum bisa menyimpulkan uang cukup: cakupan jadwal belum lengkap, "
            "ada rincian tidak diketahui, atau jadwal jatuh tempo perlu ditinjau. "
            "Lengkapi/tinjau data di Proyeksi."
        )
    elif result.safe_balance is None:
        lines.append("Batas aman belum ditetapkan; status aman belum bisa disimpulkan.")
    elif result.current_below_safe or result.forecast_below_safe:
        lines.append(
            "Saldo tercatat atau proyeksi berada di bawah batas aman "
            f"{rupiah(result.safe_balance)}. "
            + (
                f"Tanggal proyeksi pertama: {result.first_below_safe}."
                if result.first_below_safe
                else ""
            )
        )
    else:
        lines.append(
            f"Tidak di bawah batas aman {rupiah(result.safe_balance)} "
            "pada periode ini berdasarkan jadwal terkonfirmasi; bukan jaminan."
        )
    lines.append(
        "Asumsi: hanya jadwal terkonfirmasi dan sisa setelah realisasi; "
        "net harian, bukan jaminan saldo sepanjang hari."
    )
    primary = [lines[0], lines[-3], lines[-2]]
    details = (
        "\n\n### Rincian per bulan\n\n" + "\n".join("- " + line for line in lines[1:-3])
        if lines[1:-3]
        else ""
    )
    return "\n\n".join(primary) + details + "\n\n### Dasar perhitungan\n\n" + lines[-1]


def answer(
    kind,
    text,
    profile,
    ledger,
    now,
    occurrences=(),
    planning=(),
    versions=(),
    evidence=None,
    presentation=None,
):
    """Return persisted display text and optional existing Dashboard DTO."""
    text = text.casefold()
    today = now.astimezone(ZoneInfo(profile["timezone"])).date()
    basis = (
        "\n\n### Dasar perhitungan\n\n"
        f"Acuan {now.astimezone(ZoneInfo(profile['timezone'])).isoformat()} "
        f"({profile['timezone']}). Data terkonfirmasi saat pertanyaan dikirim."
    )
    if kind == "clarify":
        return (
            "Sebutkan apakah ingin ringkasan, proyeksi, simulasi pembelian, atau penghematan.",
            None,
        )
    if kind in ("summary", "categories"):
        if re.search(r"bulan lalu|tahun|kemarin", text):
            return (
                "Untuk periode lain, pilih tanggal pada Ringkasan dan pengaturan. "
                "Pertanyaan otomatis ini mendukung bulan ini.",
                None,
            )
        result = reconcile(profile, ledger, now)
        if kind == "summary":
            content = (
                f"### Ringkasan bulan ini\n\n{result.period_start}–{result.period_end}\n\n"
                f"**Saldo tercatat {rupiah(result.recorded_balance)}.**\n\n"
                f"- Pemasukan {rupiah(result.income)}\n"
                f"- Pengeluaran {rupiah(result.expense)}"
            )
        else:
            ranked = sorted(
                (c for c in result.categories if Decimal(c.expense) > 0),
                key=lambda c: (-Decimal(c.expense), c.category or ""),
            )
            content = "### Pengeluaran bulan ini\n\nKategori pengeluaran (hingga 5 terbesar):\n\n"
            content += (
                "\n".join(
                    f"- {display_literal(c.category or 'Tanpa kategori')}: {rupiah(c.expense)}"
                    for c in ranked[:5]
                )
                if ranked
                else "Belum ada pengeluaran tercatat."
            )
            content += "\n\nKategori dengan nilai sama memiliki peringkat yang sama."
        if result.partial_coverage:
            content += "\n\n**Data parsial:** hanya sejak saldo awal, bukan seluruh bulan."
        if presentation is not None:
            from app.services.assistant_presentation import summary

            presentation.update(
                summary(result, now, profile["timezone"], categories=kind == "categories")
            )
        return content + basis, result

    horizon = horizon_in(text)
    if horizon is None and re.search(r"\d+\s*(bulan|hari)|tahun|minggu", text):
        return (
            "Pilih periode 30 hari, 3 bulan, 6 bulan, atau 12 bulan; "
            "atau tanyakan sampai akhir bulan depan.",
            None,
        )
    if kind == "reduction" and horizon is None:
        return (
            "Untuk berapa lama? Kirim ulang simulasi dengan 3, 6, atau 12 bulan "
            "serta nominal dan nama jadwal bulanan yang ingin dikurangi.",
            None,
        )
    horizon = horizon or "3m"
    end = today + timedelta(days=30) if horizon == "30d" else add_months(today, int(horizon[:-1]))
    if horizon_in(text) is None:
        end = month_end(add_months(today.replace(day=1), 1))
    scenario = None
    if kind in ("purchase", "reduction"):
        amount = amount_in(text)
        if amount is None:
            return (
                "Sebutkan satu nominal positif yang jelas, misalnya Rp500.000 atau 200 ribu, "
                "lalu kirim ulang pertanyaan lengkap.",
                None,
            )
        if kind == "purchase":
            day = purchase_date(text, today)
            if day is None or not today < day <= end:
                invalid = day is not None or bool(re.search(r"\d{4}-\d|tanggal|besok", text))
                detail = (
                    f"Tanggal tidak valid. Pilih **{today + timedelta(days=1)}** "
                    f"sampai **{end}**.\n\n"
                    if invalid
                    else ""
                )
                return (
                    "Kapan rencana pembeliannya?\n\n"
                    + detail
                    + "Jawab **besok** atau tanggal **YYYY-MM-DD**."
                ), None
            scenario = SimulationInput(
                expected_revision=profile["financial_revision"],
                horizon=horizon,
                purchase_amount=amount,
                purchase_on=day,
            )
        else:
            active = [
                v
                for v in versions
                if v["effective_from"] <= today + timedelta(days=1)
                and (v["effective_until"] is None or v["effective_until"] > today)
                and not v["rule"].get("stopped")
                and v["rule"]["kind"] == "expense"
                and v["rule"]["repeat"] == "monthly"
            ]
            selected = [
                v
                for v in active
                if re.search(
                    r"\buntuk\s+" + re.escape(v["rule"]["source"].casefold()) + r"(?=[?.!,]|$)",
                    text,
                )
            ]
            if len(selected) != 1:
                names = ", ".join(display_literal(v["rule"]["source"][:80]) for v in active[:5])
                return (
                    "Jadwal pengeluaran bulanan mana yang ingin dikurangi?\n\n"
                    + (
                        "\n".join(
                            "- " + display_literal(v["rule"]["source"][:80]) for v in active[:5]
                        )
                        if names
                        else "Belum ada jadwal. Konfirmasi jadwal di **Proyeksi** terlebih dahulu."
                    )
                    + "\n\nJawab dengan **nama jadwal**."
                ), None
            scenario = SimulationInput(
                expected_revision=profile["financial_revision"],
                horizon=horizon,
                monthly_reduction=amount,
                schedule_id=selected[0]["schedule_id"],
            )
    try:
        baseline = forecast(profile, ledger, occurrences, planning, now, horizon, through=end)
        if evidence is not None:
            from app.services.financial_explanation import collect

            collect(baseline, evidence, "baseline")
        if scenario is None:
            if presentation is not None:
                from app.services.assistant_presentation import projection

                presentation.update(projection(baseline))
            return projection_text(baseline, today) + basis, None
        result = forecast(
            profile, ledger, occurrences, planning, now, horizon, scenario, through=end
        )
        if evidence is not None:
            collect(result, evidence, "scenario")
    except ApiError as error:
        if error.code != "INVALID_REDUCTION":
            raise
        return (
            "Pengurangan tidak sesuai sisa jadwal bulanan dalam periode ini. "
            "Periksa nominal, realisasi, dan jadwal di Proyeksi, lalu kirim ulang.",
            None,
        )
    delta = Decimal(result.ending_balance) - Decimal(baseline.ending_balance)
    if evidence is not None:
        minimum_delta = Decimal(result.minimum_balance) - Decimal(baseline.minimum_balance)
        evidence["facts"]["comparison.impact"] = (
            f"Tindakan mengubah saldo akhir sebesar {rupiah(delta)} dan saldo minimum "
            f"sebesar {rupiah(minimum_delta)}. "
            f"Tanggal pertama di bawah batas aman: baseline {baseline.first_below_safe}, "
            f"skenario {result.first_below_safe}. Perbandingan bersyarat pada data yang sama."
        )
    content = (
        f"**Simulasi sementara; transaksi dan jadwal tidak berubah.**\n\n"
        f"Saldo akhir sebelum simulasi: {rupiah(baseline.ending_balance)}.\n\n"
        f"**Selisih saldo akhir: {rupiah(delta)}.**\n\n"
    )
    content += "### Baseline\n\n" + projection_text(baseline, today) + "\n\n### Skenario\n\n"
    if kind == "purchase":
        content += f"Asumsi pembelian {rupiah(amount)} pada {scenario.purchase_on}.\n"
    else:
        content += (
            f"Asumsi pengurangan {rupiah(amount)} pada setiap sisa kejadian bulanan "
            f"jadwal {display_literal(selected[0]['rule']['source'][:120])}.\n\n"
        )
    if presentation is not None:
        from app.services.assistant_presentation import day_label, money_label, projection

        assumption = (
            f"Pembelian sekali {money_label(amount)} pada {day_label(scenario.purchase_on)}."
            if kind == "purchase"
            else f"Pengurangan {money_label(amount)} pada setiap sisa kejadian bulanan "
            f"jadwal {selected[0]['rule']['source'][:120]}."
        )
        presentation.update(
            projection(
                result,
                baseline=baseline,
                assumption=assumption,
                comparison_columns=["Tanpa beli", "Setelah beli"] if kind == "purchase" else None,
            )
        )
    return content + projection_text(result, today) + basis, None


def continue_query(text, metadata, now):
    """Resolve only the latest pending simulation; never reuse financial answers."""
    pending = metadata.get("query_context") if isinstance(metadata, dict) else None
    if text.strip().casefold() == "batal":
        return "clarify", "", None
    if not pending:
        return route(text), text, None
    if route(text) != "transaction":
        return route(text), text, None
    # Explicit new questions/transactions supersede a pending clarification.
    if re.search(
        r"\b(kalau|jika|simulasi|catat|mencatat|menerima|terima|bayar|saldo|kondisi|paling|cukup|proyeksi)\b",
        text.casefold(),
    ):
        return route(text), text, None
    try:
        if datetime.fromisoformat(pending["expires_at"]) <= now:
            return "clarify", "", None
        original = pending["text"]
        kind = pending["kind"]
        waiting = pending["waiting"]
        if kind not in ("purchase", "reduction") or waiting not in ("date", "schedule"):
            return route(text), text, None
    except (KeyError, TypeError, ValueError):
        return "clarify", "", None
    suffix = text.strip().rstrip("?.!,")
    if waiting == "schedule":
        suffix = "untuk " + re.sub(r"^untuk\s+", "", suffix, flags=re.I)
    combined = original + " " + suffix
    if len(combined) > 4000:
        return "clarify", "", None
    return kind, combined, pending["expires_at"]


def pending_query(kind, text, content, now, expires_at=None):
    waiting = (
        "date"
        if content.startswith("Kapan rencana pembeliannya?")
        else "schedule"
        if content.startswith("Jadwal pengeluaran bulanan mana")
        else None
    )
    if waiting is None:
        return None
    if waiting == "date":
        text = re.sub(r"\b(?:\d{4}-\d{2}-\d{2}|besok)\b", "", text, flags=re.I)
    return dict(
        kind=kind,
        text=text,
        waiting=waiting,
        expires_at=expires_at or (now + timedelta(minutes=30)).isoformat(),
    )
