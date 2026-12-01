from copy import deepcopy
from datetime import UTC, date, datetime

import pytest
from test_planning import pure_basis, rule

from app.core.errors import ApiError
from app.services.assistant_models import DraftCreateInput, SendInput
from app.services.assistant_queries import amount_in, answer, display_literal, purchase_date, route
from app.services.planning_domain import expand, forecast

NOW = datetime(2026, 1, 10, 5, tzinfo=UTC)


def test_short_purchase_question_and_invalid_date_replacement():
    from app.services.assistant_queries import continue_query, pending_query

    original = "Kalau beli Rp500.000?"
    content, _ = query("purchase", original)
    assert content == (
        "Kapan rencana pembeliannya?\n\nJawab **besok** atau tanggal **YYYY-MM-DD**."
    )
    invalid = original + " 2026-02-31"
    content, _ = query("purchase", invalid)
    assert "Tanggal tidak valid" in content and "**2026-01-11**" in content
    pending = pending_query("purchase", invalid, content, NOW)
    kind, combined, _ = continue_query("besok", {"query_context": pending}, NOW)
    content, _ = query(kind, combined)
    assert "Kapan" not in content and "Simulasi sementara" in content
    for invalid_date in ("2026-01-10", "2027-01-01"):
        content, _ = query("purchase", original + " " + invalid_date)
        assert "Tanggal tidak valid" in content


def test_display_format_preserves_values_and_escapes_dynamic_labels():
    content, _ = query("summary", "kondisi keuangan bulan ini")
    assert "### Ringkasan bulan ini\n\n" in content
    assert "**Saldo tercatat Rp1.900.000,00.**" in content
    assert "\n- Pengeluaran Rp100.000,00" in content
    assert display_literal("**Makan_hemat**") == r"\*\*Makan\_hemat\*\*"


@pytest.mark.parametrize(
    "text,kind",
    [
        ("Hari ini saya menerima Rp500.000 dari freelance dan ingin mencatatnya", "transaction"),
        ("Bagaimana kondisi keuangan saya bulan ini?", "summary"),
        ("Bulan ini saya paling banyak mengeluarkan uang untuk apa?", "categories"),
        (
            "Apakah uang saya cukup sampai akhir bulan? Bagaimana perkiraannya bulan depan?",
            "projection",
        ),
        (
            "Kalau saya mengeluarkan Rp500.000 untuk membeli barang ini, apakah masih aman?",
            "purchase",
        ),
        (
            "Kalau saya mengurangi pengeluaran Rp200.000 setiap bulan selama tiga bulan?",
            "reduction",
        ),
        ("Kalau saldo saya berubah?", "clarify"),
    ],
)
def test_appendix_intents(text, kind):
    assert route(text) == kind


@pytest.mark.parametrize(
    "text,expected",
    [
        ("Rp500.000 besok", "500000.00"),
        ("Rp500.000.", "500000.00"),
        ("Rp500 ribu besok", "500000.00"),
        ("200rb setiap bulan 3 bulan", "200000.00"),
        ("1,5 juta besok", "1500000.00"),
        ("Rp1.234,56 besok", "1234.56"),
        ("Rp-500.000", None),
        ("-Rp500.000", None),
        ("Rp−500.000", None),
        ("Rp0", None),
        ("Rp1,234", None),
        ("Rp500.00", None),
        ("Rp100 dan 200rb", None),
        ("2026-01-11 selama 3 bulan", None),
        ("Rp99999999999999999999999", None),
    ],
)
def test_exact_amounts_and_ambiguity(text, expected):
    assert amount_in(text) == expected


def query(kind, text, *, incomplete=False, missing_threshold=False):
    p, sid, occurrences, ledger, planning = pure_basis()
    ledger[0]["category"] = "Makan"
    if incomplete:
        planning = []
    if missing_threshold:
        p["safe_balance"] = None
    versions = [
        dict(schedule_id=sid, effective_from=date(2026, 1, 1), effective_until=None, rule=rule())
    ]
    before = deepcopy((p, occurrences, ledger, planning, versions))
    result = answer(kind, text, p, ledger, NOW, occurrences, planning, versions)
    assert (p, occurrences, ledger, planning, versions) == before
    return result


def test_summary_categories_partial_and_fresh_numbers():
    content, snapshot = query("summary", "kondisi keuangan bulan ini")
    assert "Rp1.900.000,00" in content
    assert snapshot.expense == "100000.00"
    content, _ = query("categories", "paling banyak untuk apa?")
    assert "Makan: Rp100.000,00" in content
    content, _ = query("summary", "kondisi keuangan bulan lalu")
    assert "pilih tanggal" in content


def test_projection_answers_both_calendar_months_and_exact_coverage():
    content, _ = query("projection", "cukup sampai akhir bulan dan bulan depan?")
    assert "Saldo akhir 2026-01-31: Rp1.400.000,00" in content
    assert "Saldo akhir 2026-02-28: Rp800.000,00" in content
    assert "di bawah batas aman" in content
    assert "bukan jaminan saldo sepanjang hari" in content
    for options, expected in [
        ({"incomplete": True}, "Belum bisa menyimpulkan"),
        ({"missing_threshold": True}, "Batas aman belum"),
    ]:
        content, _ = query("projection", "bulan depan?", **options)
        assert expected in content


def test_purchase_is_read_only_and_requires_date():
    content, _ = query("purchase", "Kalau beli Rp500.000?")
    assert "Kapan" in content
    content, _ = query("purchase", "Kalau beli Rp500.000 besok?")
    assert "Saldo akhir sebelum simulasi: Rp800.000,00" in content
    assert "Selisih saldo akhir: Rp-500.000,00" in content
    assert "Saldo akhir 2026-02-28: Rp300.000,00" in content
    assert "transaksi dan jadwal tidak berubah" in content


def test_reduction_requires_explicit_schedule_and_rejects_excess():
    content, _ = query("reduction", "Kalau mengurangi Rp200.000 setiap bulan selama 3 bulan?")
    assert "Jadwal pengeluaran bulanan mana" in content
    content, _ = query(
        "reduction", "Kalau mengurangi Rp200.000 setiap bulan selama 3 bulan untuk synthetic rent?"
    )
    assert "Selisih saldo akhir: Rp600.000,00" in content
    content, _ = query(
        "reduction", "Kalau mengurangi Rp900.000 setiap bulan selama 3 bulan untuk synthetic rent?"
    )
    assert "Pengurangan tidak sesuai" in content
    content, _ = query("reduction", "Kalau mengurangi Rp200.000 setiap bulan selama 4 bulan?")
    assert "Pilih periode" in content


def test_calendar_through_does_not_require_unrequested_coverage():
    p, _, occurrences, ledger, planning = pure_basis()
    for item in planning:
        item["confirmed_through"] = date(2026, 2, 28)
    result = forecast(p, ledger, occurrences, planning, NOW, "3m", through=date(2026, 2, 28))
    assert result.status == "complete"
    assert result.timeline[-1].on == date(2026, 2, 28)
    for end in (date(2026, 1, 10), date(2027, 1, 1)):
        with pytest.raises(ApiError):
            forecast(p, ledger, occurrences, planning, NOW, "3m", through=end)


def test_month_end_timezone_and_date_clarification():
    p, sid, _, ledger, planning = pure_basis()
    now = datetime(2026, 1, 31, 18, tzinfo=UTC)  # Already February in Jakarta.
    occurrences = expand(
        [dict(schedule_id=sid, effective_from=date(2026, 1, 1), effective_until=None, rule=rule())],
        {},
        {},
        date(2026, 2, 1),
        date(2026, 5, 1),
    )
    content, _ = answer("projection", "bulan depan", p, ledger, now, occurrences, planning)
    assert "Saldo akhir 2026-03-31" in content
    assert purchase_date("2026-02-30", date(2026, 1, 10)) is None
    assert purchase_date("2026-01-11 besok", date(2026, 1, 10)) is None


def test_explicit_draft_contract_keeps_transaction_path():
    assert SendInput(expected_revision=1, text="saldo?").intent == "auto"
    assert DraftCreateInput(expected_revision=1, text="saldo?").intent == "transaction"


@pytest.mark.integration
def test_chat_reads_owner_isolation_replay_staleness_and_no_financial_writes(account_database):
    from test_assistant import anchor

    from app.integrations.identity import Identity
    from app.services.assistant import AssistantService
    from app.services.ledger import LedgerService, TransactionInput

    class NoProvider:
        def propose(self, *_):
            raise AssertionError("Read-only questions must not contact LLM")

    a, b = Identity("demo-hebat", "chat-a"), Identity("demo-hebat", "chat-b")
    for owner in (a, b):
        anchor(account_database, owner)
    ledger = LedgerService(account_database)
    ledger.write(
        b,
        "other-income",
        "create",
        TransactionInput(
            expected_revision=1, amount="999999.00", kind="income", occurred_at=datetime.now(UTC)
        ),
    )
    service = AssistantService(account_database, NoProvider())
    before = ledger.dashboard(a)
    for index, text in enumerate(
        (
            "kondisi keuangan bulan ini",
            "paling banyak untuk apa?",
            "cukup sampai akhir bulan dan bulan depan?",
            "Kalau beli Rp500.000 besok?",
            "Kalau mengurangi Rp200.000 per bulan selama 3 bulan?",
        )
    ):
        body = SendInput(expected_revision=1, text=text)
        result = service.send(a, f"query-{index}", body)
        assert result == service.send(a, f"query-{index}", body)
        assert result.financial_revision == 1 and result.drafts == []
        reply = next(m for m in result.messages if m.role == "assistant")
        assert reply.provider_metadata["provider"] == "backend"
        assert "999.999" not in reply.content
        with pytest.raises(ApiError) as error:
            service.messages(b, result.conversation.id)
        assert error.value.status == 404
    after = ledger.dashboard(a)
    assert before.recorded_balance == after.recorded_balance
    assert ledger.list(a).items == []
    ledger.write(
        a,
        "new-income",
        "create",
        TransactionInput(
            expected_revision=1, amount="500000.00", kind="income", occurred_at=datetime.now(UTC)
        ),
    )
    fresh = service.send(
        a,
        "fresh-query",
        SendInput(expected_revision=2, text="kondisi keuangan bulan ini"),
        result.conversation.id,
    )
    assert fresh.messages[0].base_financial_revision == 2
    assert "Rp1.500.000,00" in fresh.messages[0].content
    assert any(m.base_financial_revision == 1 for m in fresh.messages)
    with pytest.raises(ApiError) as error:
        service.send(a, "stale", SendInput(expected_revision=0, text="saldo?"))
    assert error.value.code == "REVISION_STALE"


@pytest.mark.integration
def test_confirmed_schedule_chat_simulation_preserves_all_financial_state(account_database):
    from datetime import timedelta
    from zoneinfo import ZoneInfo

    from fastapi.testclient import TestClient
    from test_assistant import anchor
    from test_profiles import TestTokens

    from app.core.database import database_connection
    from app.integrations.identity import Identity
    from app.main import create_app
    from app.services.planning import PlanningService
    from app.services.planning_domain import PlanningInput, ScheduleInput

    owner = Identity("demo-hebat", "synthetic-a")
    anchor(account_database, owner)
    today = datetime.now(UTC).astimezone(ZoneInfo("Asia/Jakarta")).date()
    service = PlanningService(account_database)
    service.mutate(
        owner,
        "rent",
        "schedule:create",
        ScheduleInput(
            expected_revision=1, **{**rule(), "first_on": (today + timedelta(days=1)).isoformat()}
        ),
    )
    for rev, kind in ((2, "income"), (3, "expense")):
        service.mutate(
            owner,
            f"coverage-{kind}",
            "planning",
            PlanningInput(
                expected_revision=rev,
                kind=kind,
                confirmed_through=date(2028, 12, 31),
                no_known_schedules=kind == "income",
            ),
        )

    def financial_state():
        with database_connection(account_database) as c:
            return [
                c.execute("SELECT row_to_json(t)::text FROM " + table + " t ORDER BY 1").fetchall()
                for table in (
                    "account_profiles",
                    "ledger_transactions",
                    "confirmed_schedules",
                    "schedule_versions",
                    "planning_status",
                    "occurrence_allocations",
                    "occurrence_resolutions",
                    "warning_episodes",
                    "push_outbox",
                )
            ]

    app = create_app(account_database, verifier=TestTokens())
    with TestClient(app) as client:
        headers = {"Authorization": "Bearer synthetic-a", "Idempotency-Key": "start"}
        cid = client.post(
            "/api/v1/conversations", headers=headers, json={"expected_revision": 4}
        ).json()["conversation"]["id"]
        before = financial_state()
        path = f"/api/v1/conversations/{cid}/messages"
        headers["Idempotency-Key"] = "reduction-query"
        body = {
            "expected_revision": 4,
            "text": "Kalau mengurangi Rp200.000 setiap bulan selama 3 bulan untuk synthetic rent?",
            "intent": "auto",
        }
        response = client.post(path, headers=headers, json=body)
        assert response.status_code == 200, response.json()
        assert response.headers["cache-control"] == "no-store"
        result = response.json()
        assert result["drafts"] == []
        assert "Selisih saldo akhir: Rp600.000,00" in result["messages"][0]["content"]
        assert result == client.post(path, headers=headers, json=body).json()
        assert before == financial_state()
        assert (
            client.post(
                path,
                headers={**headers, "Authorization": "Bearer synthetic-b"},
                json={**body, "expected_revision": 0},
            ).status_code
            == 404
        )
        assert (
            client.post(path, headers=headers, json={**body, "text": "saldo?"}).status_code == 409
        )


def test_pending_purchase_short_reply_latest_basis_and_expiry():
    from datetime import timedelta

    from app.services.assistant_queries import continue_query, pending_query

    original = (
        "Kalau saya mengeluarkan Rp500.000 untuk membeli barang ini, apakah "
        "keuangan saya masih aman sampai akhir bulan? Bagaimana dampaknya terhadap "
        "kondisi keuangan saya bulan depan?"
    )
    content, _ = query("purchase", original)
    context = pending_query("purchase", original, content, NOW)
    kind, combined, expiry = continue_query("besok", {"query_context": context}, NOW)
    assert kind == "purchase" and expiry == context["expires_at"]
    content, _ = query(kind, combined)
    assert "Saldo akhir 2026-01-31: Rp900.000,00" in content
    assert "Saldo akhir 2026-02-28: Rp300.000,00" in content
    assert pending_query(kind, combined, content, NOW) is None
    assert (
        continue_query("besok", {"query_context": context}, NOW + timedelta(minutes=31))[0]
        == "clarify"
    )
    assert continue_query("batal", {"query_context": context}, NOW)[0] == "clarify"
    assert (
        continue_query(
            "Bagaimana kondisi keuangan saya bulan ini?", {"query_context": context}, NOW
        )[0]
        == "summary"
    )
    # No prior conversation metadata can supply a missing purchase date.
    assert continue_query("besok", {}, NOW)[1] == "besok"


def test_pending_reduction_short_source_and_three_months():
    from app.services.assistant_queries import continue_query, pending_query

    original = (
        "Kalau saya mengurangi pengeluaran saya sebesar Rp200.000 setiap "
        "bulan, bagaimana perkiraan kondisi keuangan saya dalam tiga bulan ke depan?"
    )
    content, _ = query("reduction", original)
    context = pending_query("reduction", original, content, NOW)
    kind, combined, _ = continue_query("synthetic rent", {"query_context": context}, NOW)
    content, _ = query(kind, combined)
    assert "Selisih saldo akhir: Rp600.000,00" in content
    assert "Saldo akhir 2026-03-31: Rp800.000,00" in content
    assert "Saldo akhir 2026-03-31: Rp200.000,00" in content
    kind, combined, _ = continue_query("jadwal lain", {"query_context": context}, NOW)
    assert "Jadwal pengeluaran bulanan mana" in query(kind, combined)[0]


def test_original_participant_income_fake_is_only_advisory():
    from app.integrations.draft_validation import validate_draft
    from app.integrations.providers import FakeLlm

    item = validate_draft(
        FakeLlm().propose(
            (
                "Saya baru saja menerima Rp500.000 dari pekerjaan freelance hari ini. "
                "Tolong catat sebagai pemasukan."
            ),
            {"reference_on": "2026-01-10"},
        )
    ).items[0]
    assert item.kind == "income" and item.amount == "500000.00"
    assert item.income_source == "freelance" and item.occurred_on == date(2026, 1, 10)


def test_clarification_recomputes_after_new_confirmed_financial_data():
    from app.services.assistant_queries import continue_query, pending_query

    p, sid, occurrences, ledger, planning = pure_basis()
    original = "Kalau saya membeli Rp500.000 sampai bulan depan?"
    first, _ = answer("purchase", original, p, ledger, NOW, occurrences, planning)
    context = pending_query("purchase", original, first, NOW)
    kind, text, _ = continue_query("besok", {"query_context": context}, NOW)
    p["opening_balance"] += 100000
    p["financial_revision"] += 1
    result, _ = answer(kind, text, p, ledger, NOW, occurrences, planning)
    assert "Saldo akhir 2026-02-28: Rp400.000,00" in result
    assert (
        continue_query(
            "kondisi keuangan bulan ini", {"query_context": context}, NOW.replace(hour=6)
        )[0]
        == "summary"
    )
    assert continue_query("besok", {"query_context": {"expires_at": "bad"}}, NOW)[0] == "clarify"


@pytest.mark.integration
def test_pending_purchase_persists_reload_replay_and_owner_boundary(account_database):
    from test_assistant import anchor

    from app.integrations.identity import Identity
    from app.integrations.providers import FakeLlm
    from app.services.assistant import AssistantService

    owner = Identity("demo-hebat", "rq2-context")
    other = Identity("demo-hebat", "rq2-other")
    anchor(account_database, owner)
    service = AssistantService(account_database, FakeLlm())
    first = service.send(
        owner,
        "question",
        SendInput(expected_revision=1, text="Kalau saya membeli Rp500.000 sampai bulan depan?"),
    )
    cid = first.conversation.id
    reloaded = service.messages(owner, cid)
    reply = next(m for m in reloaded.messages if m.role == "assistant")
    assert reply.provider_metadata["query_context"]["waiting"] == "date"
    body = SendInput(expected_revision=1, text="besok")
    result = service.send(owner, "date-answer", body, cid)
    assert result == service.send(owner, "date-answer", body, cid)
    assert any("Simulasi sementara" in m.content for m in result.messages)
    assert result.drafts == [] and result.financial_revision == 1
    assert service.list(owner).items == []
    with pytest.raises(ApiError) as error:
        service.messages(other, cid)
    assert error.value.status == 404
