import json
from copy import deepcopy
from datetime import date
from decimal import Decimal
from pathlib import Path

import pytest
from test_assistant_queries import NOW
from test_planning import pure_basis, rule

from app.services.assistant_presentation import money_label
from app.services.assistant_queries import answer


def test_period_summary_uses_actual_dates_and_confirmed_totals():
    from app.services.assistant_presentation import summary
    from app.services.ledger import reconcile

    p, _, _, ledger, _ = pure_basis()
    result = reconcile(p, ledger, NOW, date(2026, 1, 5), date(2026, 1, 10))
    view = summary(result, NOW, p["timezone"], period=True)
    assert view["title"] == "Ringkasan keuangan periode ini"
    assert view["subtitle"] == "5 Januari 2026–10 Januari 2026"
    assert view["rows"][0]["values"] == [money_label(result.recorded_balance)]
    assert len(view["rows"]) == 3


def query(kind="purchase", text="Kalau beli Rp500.000 besok?", *, setup=None):
    p, sid, occurrences, ledger, planning = pure_basis()
    ledger[0]["category"] = "Makan"
    if setup:
        setup(p, planning)
    before = deepcopy((p, occurrences, ledger, planning))
    view = {}
    versions = [
        dict(schedule_id=sid, effective_from=date(2026, 1, 1), effective_until=None, rule=rule())
    ]
    content, _ = answer(
        kind, text, p, ledger, NOW, occurrences, planning, versions, presentation=view
    )
    assert before == (p, occurrences, ledger, planning)
    return view, content


def test_shared_mobile_simulation_fixture_and_legacy_text():
    view, content = query()
    expected = json.loads(
        (
            Path(__file__).resolve().parents[2]
            / "contracts/examples/assistant-presentation-v1.json"
        ).read_text(encoding="utf-8")
    )
    assert view == expected
    assert "Saldo akhir 2026-02-28: Rp300.000,00" in content
    assert "transaksi dan jadwal tidak berubah" in view["notice"]
    # Both scenarios already breach: do not attribute the existing risk to the
    # proposed purchase simply because its balance is lower.
    assert "membuat" not in view["title"]


def test_new_breach_current_breach_and_equality_have_distinct_conclusions():
    view, _ = query(setup=lambda p, _: p.update(safe_balance=Decimal("500000.00")))
    assert "Rencana ini membuat" in view["title"]
    view, _ = query(setup=lambda p, _: p.update(safe_balance=Decimal("2000000.00")))
    assert "Saldo tercatat sudah" in view["title"]
    view, _ = query(
        "projection", "bulan depan", setup=lambda p, _: p.update(safe_balance=Decimal("800000.00"))
    )
    assert "tidak di bawah" in view["title"]
    assert view["rows"][3]["values"] == ["Tidak terjadi"]


def test_incomplete_and_missing_threshold_never_claim_safety():
    view, _ = query(setup=lambda _, planning: planning.clear())
    assert view["status"] == "needs_review"
    assert "belum cukup" in view["title"]
    assert view["rows"][3]["values"] == ["Belum dapat dinilai", "Belum dapat dinilai"]
    view, _ = query(setup=lambda p, _: p.update(safe_balance=None))
    assert "belum ditetapkan" in view["title"]
    assert view["rows"][3]["values"] == ["Batas belum diatur", "Batas belum diatur"]


def test_exact_negative_fractional_and_large_display_values():
    assert money_label("-1000.01") == "-Rp1.000,01"
    assert money_label("999999999999999999.99") == "Rp999.999.999.999.999.999,99"
    view, _ = query(
        "projection", "bulan depan", setup=lambda p, _: p.update(opening_balance=Decimal("-0.01"))
    )
    assert view["rows"][0]["values"] == ["-Rp1.200.000,01"]


def test_summary_categories_and_clarifications_do_not_duplicate_snapshots():
    view, _ = query("summary", "kondisi keuangan bulan ini")
    assert view["columns"] == ["Jumlah"]
    assert view["rows"][0]["values"] == ["Rp1.900.000"]
    assert view["status"] == "needs_review"  # Opening anchor is inside January.
    view, _ = query("categories", "pengeluaran terbesar")
    assert view["rows"] == [{"label": "Makan", "values": ["Rp100.000"]}]
    view, content = query(text="Kalau beli Rp500.000?")
    assert view == {} and "Kapan" in content


def test_projection_and_reduction_keep_intermediate_calendar_months():
    view, _ = query("projection", "3 bulan")
    assert view["kind"] == "projection" and len(view["columns"]) == 1
    assert [r["label"] for r in view["rows"][-3:]] == [
        "Akhir Januari 2026",
        "Akhir Februari 2026",
        "Akhir Maret 2026",
    ]
    view, _ = query(
        "reduction", "Kalau mengurangi Rp200.000 setiap bulan selama 3 bulan untuk synthetic rent?"
    )
    assert view["rows"][0]["values"] == ["Rp200.000", "Rp800.000"]
    assert "Pengurangan Rp200.000" in view["assumptions"][0]


@pytest.mark.parametrize("changed", [False, True])
def test_provider_outage_preserves_structure_and_refreshes_it_after_a_write(monkeypatch, changed):
    """Exercise the real completion branch with a fake transaction boundary.

    Database concurrency and ownership enforcement remain integration checks.
    """
    from datetime import datetime
    from types import SimpleNamespace

    from app.services import assistant as module
    from app.services.accounts import AccountService
    from app.services.assistant import AssistantService
    from app.services.assistant_models import SendInput

    p, _, occurrences, ledger, planning = pure_basis()
    view, content = query()
    stored = {"presentation": view}
    work = {
        "explanation": {},
        "content": content,
        "message_id": "synthetic-message",
        "text": "Kalau beli Rp500.000 besok?",
        "kind": "purchase",
        "revision": p["financial_revision"],
        "owner": "synthetic-owner",
    }
    if changed:
        p["financial_revision"] += 1
        p["opening_balance"] += Decimal("100000.00")

    class Unavailable:
        def explain(self, *_):
            raise TimeoutError("synthetic outage")

    class Clock(datetime):
        @classmethod
        def now(cls, *_):
            return NOW

    class Connection:
        def execute(self, sql, params):
            if sql.startswith("SELECT * FROM ledger_transactions"):
                return SimpleNamespace(fetchall=lambda: ledger)
            if sql.startswith("SELECT * FROM planning_status"):
                return SimpleNamespace(fetchall=lambda: planning)
            assert sql.startswith("UPDATE assistant_messages")
            assert params[-2:] == ("demo-hebat", "synthetic-owner")
            stored.update(params[1].obj)
            return None

    service = AssistantService(SimpleNamespace(app_env="test"), Unavailable())
    calls = 0

    def run(identity, callback):
        nonlocal calls
        calls += 1
        if calls == 1:
            return {"conversation_id": "synthetic-conversation"}, work
        return callback(Connection(), p, ("demo-hebat", "synthetic-owner"))

    monkeypatch.setattr(service, "run", run)
    monkeypatch.setattr(service, "active", lambda *_: None)
    monkeypatch.setattr(service, "messages", lambda *_: stored)
    monkeypatch.setattr(AccountService, "require_consent", lambda *_: None)
    monkeypatch.setattr(module, "datetime", Clock)
    monkeypatch.setattr(module, "snapshot", lambda *_: ([], [], []))
    monkeypatch.setattr(module, "all_occurrences", lambda *_: occurrences)
    result = service.send(None, "synthetic-key", SendInput(expected_revision=7, text=work["text"]))
    assert result["presentation"]["rows"][0]["values"] == (
        ["Rp900.000", "Rp400.000"] if changed else ["Rp800.000", "Rp300.000"]
    )
    assert result["explanation_outcome"] == ("stale" if changed else "fallback")
