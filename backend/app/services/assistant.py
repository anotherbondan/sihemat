"""Account-scoped advisory workflow. Only explicit confirm composes a ledger command."""

import hashlib
import json
from datetime import UTC, datetime, timedelta
from time import perf_counter_ns
from uuid import uuid4
from zoneinfo import ZoneInfo

from psycopg.types.json import Jsonb
from pydantic import BaseModel

from app.core.errors import ApiError
from app.integrations.draft_validation import validate_draft
from app.integrations.durable_budget import owner_hash
from app.integrations.indonesian import LANGUAGE_VERSION, PROMPT_VERSION
from app.integrations.live_providers import DraftProviderError
from app.services.assistant_models import (
    AssistantResponse,
    Conversation,
    DraftConfirmInput,
    Message,
    draft_view,
    effective_proposal,
)
from app.services.assistant_queries import answer, continue_query, horizon_in, pending_query
from app.services.ledger import LedgerService, Mutation, TransactionInput, reconcile
from app.services.planning import all_occurrences, snapshot
from app.services.planning_domain import add_months


class AssistantService(LedgerService):
    def __init__(self, settings, adapter):
        super().__init__(settings)
        self.adapter = adapter

    @staticmethod
    def revision(p, expected):
        if expected != p["financial_revision"]:
            raise ApiError(409, "REVISION_STALE", "Data berubah. Muat ulang dan tinjau kembali.")

    @staticmethod
    def payload(body):
        return body.model_dump(mode="json") if isinstance(body, BaseModel) else body

    @classmethod
    def digest(cls, body):
        return hashlib.sha256(json.dumps(cls.payload(body), sort_keys=True).encode()).hexdigest()

    @classmethod
    def receipt(cls, c, o, key, operation, body):
        row = c.execute(
            "SELECT operation,body_hash,result FROM financial_receipts "
            "WHERE firebase_project_id=%s AND owner_uid=%s AND operation_key=%s",
            (*o, key),
        ).fetchone()
        if row and (row["operation"] != operation or row["body_hash"] != cls.digest(body)):
            raise ApiError(409, "KEY_CONFLICT", "Kunci operasi telah digunakan.")
        return row["result"] if row else None

    @classmethod
    def remember(cls, c, o, key, operation, body, result):
        # Advisory receipts retain references/hash only, never raw chat/proposal text.
        c.execute(
            "INSERT INTO financial_receipts(firebase_project_id,owner_uid,operation_key,"
            "operation,body_hash,result) VALUES (%s,%s,%s,%s,%s,%s)",
            (*o, key, operation, cls.digest(body), Jsonb(result)),
        )

    @staticmethod
    def active(c, o, cid):
        row = c.execute(
            "SELECT id,title,created_at FROM assistant_conversations WHERE id=%s "
            "AND firebase_project_id=%s AND owner_uid=%s AND deleted_at IS NULL",
            (cid, *o),
        ).fetchone()
        if row is None:
            raise ApiError(404, "NOT_FOUND", "Percakapan tidak ditemukan atau telah dihapus.")
        return Conversation(**row)

    @staticmethod
    def draft_row(c, o, did):
        row = c.execute(
            "SELECT d.* FROM transaction_drafts d JOIN assistant_conversations s "
            "ON s.id=d.conversation_id WHERE d.id=%s AND d.firebase_project_id=%s "
            "AND d.owner_uid=%s AND s.deleted_at IS NULL",
            (did, *o),
        ).fetchone()
        if row is None:
            raise ApiError(404, "NOT_FOUND", "Draft tidak ditemukan atau telah dihapus.")
        return row

    @staticmethod
    def new_conversation(c, o, title):
        return Conversation(
            **c.execute(
                "INSERT INTO assistant_conversations(id,firebase_project_id,"
                "owner_uid,title) VALUES (%s,%s,%s,%s) RETURNING id,title,created_at",
                (uuid4(), *o, title),
            ).fetchone()
        )

    def create(self, identity, key, body):
        def apply(c, p, o):
            old = self.receipt(c, o, key, "conversation:create", body)
            if old:
                conversation = self.active(c, o, old["conversation_id"])
            else:
                self.revision(p, body.expected_revision)
                conversation = self.new_conversation(c, o, body.title)
                self.remember(
                    c,
                    o,
                    key,
                    "conversation:create",
                    body,
                    {"conversation_id": str(conversation.id)},
                )
            return AssistantResponse(
                financial_revision=p["financial_revision"], conversation=conversation
            )

        return self.run(identity, apply)

    def conversations(self, identity, cursor=None, limit=50, *, latest_only=False):
        def read(c, p, o):
            if latest_only:
                if cursor is not None:
                    raise ApiError(422, "INVALID_CURSOR", "Pilihan terbaru tidak memakai cursor.")
                rows = c.execute(
                    "SELECT id,title,created_at FROM assistant_conversations "
                    "WHERE firebase_project_id=%s AND owner_uid=%s AND deleted_at IS NULL "
                    "ORDER BY created_at DESC,id ASC LIMIT 1",
                    o,
                ).fetchall()
                return AssistantResponse(
                    financial_revision=p["financial_revision"],
                    conversations=[Conversation(**r) for r in rows],
                    selection_order="created_at_desc",
                )
            rows = c.execute(
                "SELECT id,title,created_at FROM assistant_conversations "
                "WHERE firebase_project_id=%s AND owner_uid=%s AND deleted_at IS NULL "
                "AND (%s::uuid IS NULL OR id>%s::uuid) ORDER BY id LIMIT %s",
                (*o, cursor, cursor, limit + 1),
            ).fetchall()
            return AssistantResponse(
                financial_revision=p["financial_revision"],
                conversations=[Conversation(**r) for r in rows[:limit]],
                next_cursor=str(rows[limit - 1]["id"]) if len(rows) > limit else None,
            )

        return self.run(identity, read)

    @staticmethod
    def message(c, o, row):
        draft_ids = c.execute(
            "SELECT id FROM transaction_drafts WHERE message_id=%s "
            "AND firebase_project_id=%s AND owner_uid=%s ORDER BY id",
            (row["id"], *o),
        ).fetchall()
        return Message(
            **{k: row[k] for k in Message.model_fields if k != "draft_ids"},
            draft_ids=[d["id"] for d in draft_ids],
        )

    def messages(self, identity, cid, cursor=None, limit=50):
        def read(c, p, o):
            convo = self.active(c, o, cid)
            rows = c.execute(
                "SELECT * FROM assistant_messages WHERE conversation_id=%s "
                "AND firebase_project_id=%s AND owner_uid=%s AND (%s::bigint IS "
                "NULL OR position<%s) "
                "ORDER BY position DESC LIMIT %s",
                (cid, *o, cursor, cursor, limit + 1),
            ).fetchall()
            return AssistantResponse(
                financial_revision=p["financial_revision"],
                conversation=convo,
                messages=[self.message(c, o, r) for r in rows[:limit]],
                drafts=[
                    draft_view(d, p, datetime.now(UTC))
                    for d in c.execute(
                        "SELECT * FROM transaction_drafts WHERE firebase_project_id=%s AND"
                        " owner_uid=%s "
                        "AND message_id=ANY(%s) ORDER BY id LIMIT 100",
                        (*o, [r["id"] for r in rows[:limit]]),
                    ).fetchall()
                ],
                next_cursor=str(rows[limit - 1]["position"]) if len(rows) > limit else None,
            )

        return self.run(identity, read)

    def drafts(self, identity, cid=None, cursor=None, limit=50):
        def read(c, p, o):
            if cid is not None:
                self.active(c, o, cid)
            rows = c.execute(
                "SELECT d.* FROM transaction_drafts d JOIN assistant_conversations s "
                "ON s.id=d.conversation_id WHERE d.firebase_project_id=%s AND d.owner_uid=%s "
                "AND s.deleted_at IS NULL AND (%s::uuid IS NULL OR d.conversation_id=%s::uuid) "
                "AND (%s::uuid IS NULL OR d.id>%s::uuid) ORDER BY d.id LIMIT %s",
                (*o, cid, cid, cursor, cursor, limit + 1),
            ).fetchall()
            return AssistantResponse(
                financial_revision=p["financial_revision"],
                drafts=[draft_view(r, p, datetime.now(UTC)) for r in rows[:limit]],
                next_cursor=str(rows[limit - 1]["id"]) if len(rows) > limit else None,
            )

        return self.run(identity, read)

    def draft(self, identity, did):
        return self.run(
            identity,
            lambda c, p, o: AssistantResponse(
                financial_revision=p["financial_revision"],
                draft=draft_view(self.draft_row(c, o, did), p, datetime.now(UTC)),
            ),
        )

    @staticmethod
    def insert_message(
        c, o, cid, role, content, state, reference, revision, insight=None, metadata=None
    ):
        return c.execute(
            "INSERT INTO assistant_messages(id,conversation_id,firebase_project_id,"
            "owner_uid,role,content,state,reference_at,base_financial_revision,insight,provider_metadata)"
            " "
            "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s) RETURNING *",
            (
                uuid4(),
                cid,
                *o,
                role,
                content,
                state,
                reference,
                revision,
                Jsonb(insight) if insight else None,
                Jsonb(metadata or {}),
            ),
        ).fetchone()

    def send(self, identity, key, body, cid=None):
        operation = f"assistant:send:{cid or 'new'}"

        def prepare(c, p, o):
            old = self.receipt(c, o, key, operation, body)
            if old:
                self.active(c, o, old["conversation_id"])
                return old, None
            self.revision(p, body.expected_revision)
            convo = (
                self.active(c, o, cid)
                if cid is not None
                else self.new_conversation(c, o, "Percakapan")
            )
            now = datetime.now(UTC)
            user = self.insert_message(
                c, o, convo.id, "user", body.text, "processing", now, p["financial_revision"]
            )
            ref = {"conversation_id": str(convo.id), "user_message_id": str(user["id"])}
            query_text, expires = body.text, None
            if body.intent == "auto":
                previous = c.execute(
                    "SELECT provider_metadata FROM assistant_messages WHERE conversation_id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s AND id<>%s "
                    "ORDER BY position DESC LIMIT 1",
                    (convo.id, *o, user["id"]),
                ).fetchone()
                kind, query_text, expires = continue_query(
                    body.text, previous["provider_metadata"] if previous else {}, now
                )
            else:
                kind = body.intent
            if kind != "transaction":
                evidence = {}
                presentation = {}
                ledger = c.execute(
                    "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
                    "AND owner_uid=%s AND deleted_at IS NULL",
                    o,
                ).fetchall()
                if kind == "insight":
                    insight = reconcile(p, ledger, now, body.period_start, body.period_end)
                    from app.services.assistant_presentation import summary

                    presentation.update(summary(insight, now, p["timezone"], period=True))
                    from app.services.assistant_queries import rupiah

                    content = (
                        "### Ringkasan keuangan periode ini\n\n"
                        f"{insight.period_start}–{insight.period_end}\n\n"
                        f"**Saldo tercatat: {rupiah(insight.recorded_balance)}**\n\n"
                        f"- Pemasukan: {rupiah(insight.income)}\n"
                        f"- Pengeluaran: {rupiah(insight.expense)}"
                    )
                    if insight.partial_coverage:
                        content += "\n\n**Data parsial:** hanya sejak saldo awal."
                else:
                    occurrences, planning, versions = [], [], []
                    if kind in ("projection", "purchase", "reduction"):
                        today = now.astimezone(ZoneInfo(p["timezone"])).date()
                        horizon = horizon_in(query_text.casefold()) or "3m"
                        end = (
                            today + timedelta(days=30)
                            if horizon == "30d"
                            else add_months(today, int(horizon[:-1]))
                        )
                        occurrences = all_occurrences(c, o, end)
                        versions, _, _ = snapshot(c, o)
                        planning = c.execute(
                            "SELECT * FROM planning_status WHERE firebase_project_id=%s "
                            "AND owner_uid=%s",
                            o,
                        ).fetchall()
                    content, insight = answer(
                        kind,
                        query_text,
                        p,
                        ledger,
                        now,
                        occurrences,
                        planning,
                        versions,
                        evidence,
                        presentation,
                    )
                reply = self.insert_message(
                    c,
                    o,
                    convo.id,
                    "assistant",
                    content,
                    "ready",
                    now,
                    p["financial_revision"],
                    insight.model_dump(mode="json") if insight else None,
                    {
                        "provider": "backend",
                        "rule_version": "chat-queries-v2",
                        "intent": kind,
                        "presentation": presentation or None,
                        "query_context": pending_query(
                            kind,
                            previous["provider_metadata"]["query_context"]["text"]
                            if expires
                            else query_text,
                            content,
                            now,
                            expires,
                        ),
                    },
                )
                c.execute(
                    "UPDATE assistant_messages SET state='ready' WHERE id=%s AND "
                    "firebase_project_id=%s AND owner_uid=%s",
                    (user["id"], *o),
                )
                work = None
                if evidence.get("facts"):
                    work = {
                        "explanation": evidence,
                        "content": content,
                        "message_id": reply["id"],
                        "text": query_text,
                        "kind": kind,
                        "revision": p["financial_revision"],
                        "owner": owner_hash(*o),
                    }
            else:
                local = now.astimezone(ZoneInfo(p["timezone"])).date()
                work = {
                    "profile": dict(p),
                    "reference": now,
                    "context": {
                        "budget_owner": owner_hash(*o),
                        "reference_at": now.isoformat(),
                        "timezone": p["timezone"],
                        "reference_on": local.isoformat(),
                        "yesterday_on": (local - timedelta(days=1)).isoformat(),
                    },
                }
            self.remember(c, o, key, operation, body, ref)
            return ref, work

        ref, work = self.run(identity, prepare)
        if work is not None and "explanation" in work:
            from app.services.accounts import AccountService
            from app.services.financial_explanation import VERSION, render

            AccountService(self.settings).require_consent(identity)

            extra = None
            metadata = {"explanation_version": VERSION, "explanation_outcome": "fallback"}
            try:
                output = self.adapter.explain(
                    work["text"], work["explanation"], {"budget_owner": work["owner"]}
                )
                extra = render(output, work["explanation"])
                metadata.update(getattr(output, "metadata", {}))
                metadata["explanation_outcome"] = "validated_evidence"
            except Exception:
                pass  # Deterministic answer remains available; no raw provider error logging.

            def finish_explanation(c, p, o):
                self.active(c, o, ref["conversation_id"])
                if (
                    self.settings.app_env == "participant"
                    and c.execute(
                        "SELECT 1 FROM participant_consents WHERE firebase_project_id=%s "
                        "AND owner_uid=%s AND notice_version=%s",
                        (*o, self.settings.notice_version),
                    ).fetchone()
                    is None
                ):
                    raise ApiError(403, "CONSENT_REQUIRED", "Tinjau pemberitahuan terbaru.")
                if p["financial_revision"] != work["revision"]:
                    current = datetime.now(UTC)
                    today = current.astimezone(ZoneInfo(p["timezone"])).date()
                    horizon = horizon_in(work["text"].casefold()) or "3m"
                    end = (
                        today + timedelta(days=30)
                        if horizon == "30d"
                        else add_months(today, int(horizon[:-1]))
                    )
                    ledger = c.execute(
                        "SELECT * FROM ledger_transactions WHERE firebase_project_id=%s "
                        "AND owner_uid=%s AND deleted_at IS NULL",
                        o,
                    ).fetchall()
                    versions, _, _ = snapshot(c, o)
                    planning = c.execute(
                        "SELECT * FROM planning_status WHERE firebase_project_id=%s "
                        "AND owner_uid=%s",
                        o,
                    ).fetchall()
                    text, _ = answer(
                        work["kind"],
                        work["text"],
                        p,
                        ledger,
                        current,
                        all_occurrences(c, o, end),
                        planning,
                        versions,
                        presentation=(fresh_presentation := {}),
                    )
                    text = "Data berubah; penilaian berikut diperbarui oleh backend.\n" + text
                    # Never retain the old structured numbers when recomputing
                    # the legacy content after an intervening financial write.
                    metadata["presentation"] = fresh_presentation or None
                    metadata["explanation_outcome"] = "stale"
                else:
                    text = work["content"] + ("\n\n" + extra if extra else "")
                c.execute(
                    "UPDATE assistant_messages SET content=%s, "
                    "provider_metadata=provider_metadata || %s WHERE id=%s "
                    "AND firebase_project_id=%s AND owner_uid=%s",
                    (text, Jsonb(metadata), work["message_id"], *o),
                )

            self.run(identity, finish_explanation)
            return self.messages(identity, ref["conversation_id"])
        if work is not None:
            started = perf_counter_ns()
            provider_metadata = {}
            try:
                proposal = self.adapter.propose(body.text, work["context"])
                provider_metadata = getattr(proposal, "metadata", {})
                # Live adapters attach metadata using a dict subclass. Validate
                # the JSON body, not the trusted Python response wrapper type.
                extraction = validate_draft(
                    dict(proposal) if isinstance(proposal, dict) else proposal
                )
            except DraftProviderError as error:
                provider_metadata = {
                    "failure_category": error.category,
                    "http_status": error.http_status,
                    "fallback_attempted": getattr(error, "fallback_attempted", False),
                }
                if getattr(error, "attempted_model", None):
                    provider_metadata["model"] = error.attempted_model
                extraction = None
            except Exception:
                # Provider output/errors are untrusted. Never log or persist exception payloads.
                provider_metadata = {"failure_category": "unexpected_adapter_error"}
                extraction = None

            latency_ms = (perf_counter_ns() - started) // 1_000_000

            def finish(c, p, o):
                self.active(c, o, ref["conversation_id"])  # Recheck tombstone after provider work.
                user = c.execute(
                    "SELECT * FROM assistant_messages WHERE id=%s AND "
                    "firebase_project_id=%s AND owner_uid=%s AND state='processing'",
                    (ref["user_message_id"], *o),
                ).fetchone()
                if user is None:
                    return
                content = "**Draft belum tersimpan sebagai transaksi.**\n\nTinjau setiap item."
                if extraction is not None and extraction.clarification_questions:
                    from app.services.assistant_queries import display_literal

                    content += "\n\n" + "\n".join(
                        "- " + display_literal(question)
                        for question in extraction.clarification_questions
                    )
                if extraction is None:
                    content = (
                        "Draft sementara tidak tersedia. Gunakan formulir transaksi manual "
                        "atau kirim ulang sebagai permintaan baru."
                    )
                    if provider_metadata.get("failure_category") == "account_privacy_conflict":
                        content = (
                            "Layanan AI diblokir oleh pengaturan privasi penyedia. "
                            "Hubungi pengelola aplikasi. Gunakan formulir transaksi manual."
                        )
                    else:
                        category = provider_metadata.get("failure_category")
                        status = provider_metadata.get("http_status")
                        detail = {
                            "usage_accounting_error": "Pencatatan pemakaian layanan AI bermasalah.",
                            "timeout": "Penyedia AI tidak merespons tepat waktu.",
                            "network_error": "Koneksi ke penyedia AI gagal.",
                            "transport_error": "Koneksi ke penyedia AI gagal.",
                            "invalid_draft": "Respons AI belum memenuhi format draft yang valid.",
                            "invalid_content": "Isi respons AI tidak dapat dibaca.",
                            "incomplete_content": "Respons AI belum lengkap.",
                            "missing_usage": "Informasi pemakaian dari penyedia AI tidak lengkap.",
                            "invalid_usage": "Informasi biaya dari penyedia AI tidak valid.",
                            "unexpected_route": "Jalur respons AI tidak sesuai konfigurasi.",
                            "schema_constraint_rejected": "Format draft ditolak penyedia AI.",
                            "routing_policy_conflict": "Aturan privasi/routing menolak permintaan.",
                        }.get(category)
                        if category == "http_error":
                            detail = {
                                401: "Autentikasi layanan AI ditolak oleh penyedia.",
                                403: "Akses layanan AI ditolak oleh penyedia.",
                                402: "Kredit atau batas tagihan AI menghalangi permintaan.",
                                429: "Batas permintaan penyedia AI sedang tercapai.",
                                400: "Penyedia AI menolak konfigurasi permintaan draft.",
                                422: "Penyedia AI menolak konfigurasi permintaan draft.",
                            }.get(status, "Penyedia AI sementara tidak dapat melayani permintaan.")
                        if detail:
                            content += "\n\n" + detail
                message = self.insert_message(
                    c,
                    o,
                    ref["conversation_id"],
                    "assistant",
                    content,
                    "ready" if extraction else "unavailable",
                    work["reference"],
                    work["profile"]["financial_revision"],
                    metadata={
                        "provider": self.settings.llm_adapter,
                        "model": self.settings.llm_primary_model
                        if self.settings.llm_adapter == "openrouter"
                        else "synthetic-fixtures-v1",
                        "input_kind": body.input_kind,
                        "schema_version": "0.1",
                        "prompt_version": PROMPT_VERSION
                        if self.settings.llm_adapter == "openrouter"
                        else "m3-advisory-v1",
                        "language_version": LANGUAGE_VERSION,
                        "rule_version": "m3-draft-v1",
                        "latency_ms": latency_ms,
                        "outcome": "valid_proposal" if extraction else "unavailable",
                        "token_count": None,
                        **provider_metadata,
                    },
                )
                if extraction:
                    for item in extraction.items:
                        proposed = effective_proposal(item, work["profile"], work["reference"])
                        c.execute(
                            "INSERT INTO transaction_drafts(id,conversation_id,message_id,"
                            "firebase_project_id,owner_uid,proposal,occurred_at,time_source,"
                            "base_financial_revision,reference_at,timezone,expires_at) "
                            "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                            (
                                uuid4(),
                                ref["conversation_id"],
                                message["id"],
                                *o,
                                Jsonb(item.model_dump(mode="json")),
                                proposed,
                                "date_proposal" if proposed else "unresolved",
                                work["profile"]["financial_revision"],
                                work["reference"],
                                work["profile"]["timezone"],
                                work["reference"] + timedelta(minutes=30),
                            ),
                        )
                c.execute(
                    "UPDATE assistant_messages SET state='ready' WHERE id=%s AND "
                    "firebase_project_id=%s AND owner_uid=%s",
                    (user["id"], *o),
                )

            self.run(identity, finish)
        # Receipt is reference-only: deletion cannot replay removed messages or drafts.
        return self.messages(identity, ref["conversation_id"])

    def edit(self, identity, key, did, body):
        operation = f"draft:edit:{did}"

        def apply(c, p, o):
            old = self.receipt(c, o, key, operation, body)
            row = self.draft_row(c, o, did)
            if old is None:
                self.revision(p, body.expected_revision)
                if row["confirmed_transaction_id"] is not None:
                    raise ApiError(409, "DRAFT_ALREADY_CONFIRMED", "Draft sudah menjadi transaksi.")
                if row["expires_at"] <= datetime.now(UTC):
                    raise ApiError(
                        409, "DRAFT_EXPIRED", "Draft kedaluwarsa. Kirim permintaan baru."
                    )
                if row["draft_version"] != body.expected_draft_version:
                    raise ApiError(409, "DRAFT_STALE", "Draft berubah. Muat ulang dan tinjau.")
                same_time = (
                    body.occurred_at == row["occurred_at"]
                    and (body.item.occurred_on.isoformat() if body.item.occurred_on else None)
                    == row["proposal"]["occurred_on"]
                )
                time_source = (
                    (row["time_source"] if same_time else "user_timestamp")
                    if body.occurred_at
                    else "unresolved"
                )
                row = c.execute(
                    "UPDATE transaction_drafts SET proposal=%s,occurred_at=%s,"
                    "time_source=%s,reviewed=TRUE,draft_version=draft_version+1,base_financial_revision=%s"
                    " "
                    "WHERE id=%s AND firebase_project_id=%s AND owner_uid=%s RETURNING *",
                    (
                        Jsonb(body.item.model_dump(mode="json")),
                        body.occurred_at,
                        time_source,
                        p["financial_revision"],
                        did,
                        *o,
                    ),
                ).fetchone()
                self.remember(c, o, key, operation, body, {"draft_id": str(did)})
            return AssistantResponse(
                financial_revision=p["financial_revision"],
                draft=draft_view(row, p, datetime.now(UTC)),
            )

        return self.run(identity, apply)

    def confirm(self, identity, key, did, body: DraftConfirmInput):
        operation = f"draft:confirm:{did}"

        def apply(c, p, o):
            old = self.receipt(c, o, key, operation, body)
            if old is not None:
                return Mutation.model_validate(old)
            row = self.draft_row(c, o, did)
            if row["confirmed_transaction_id"] is not None:
                raise ApiError(409, "DRAFT_ALREADY_CONFIRMED", "Draft sudah menjadi transaksi.")
            self.revision(p, body.expected_revision)
            draft = draft_view(row, p, datetime.now(UTC))
            if (
                draft.status in ("expired", "stale")
                or draft.draft_version != body.expected_draft_version
            ):
                raise ApiError(
                    409, "DRAFT_STALE", "Draft kedaluwarsa atau acuan berubah. Tinjau ulang."
                )
            if not draft.reviewed:
                raise ApiError(
                    409,
                    "DRAFT_REVIEW_REQUIRED",
                    "Tinjau dan simpan koreksi draft sebelum konfirmasi.",
                )
            if draft.status != "needs_confirmation":
                raise ApiError(
                    422, "DRAFT_INCOMPLETE", "Lengkapi nominal, arah, tanggal dan waktu efektif."
                )
            tx = TransactionInput(
                expected_revision=body.expected_revision,
                amount=draft.item.amount,
                kind=draft.item.kind,
                occurred_at=draft.occurred_at,
                category=draft.item.category,
                note=draft.item.description,
                income_source=draft.item.income_source,
                essentiality=draft.item.essentiality,
            )
            result = self.financial_command(
                key, operation, tx, receipt_payload=body.model_dump(mode="json")
            )(c, p, o)
            c.execute(
                "UPDATE transaction_drafts SET confirmed_transaction_id=%s WHERE id=%s "
                "AND firebase_project_id=%s AND owner_uid=%s",
                (result.transaction.id, did, *o),
            )
            return result

        return self.run(identity, apply)

    def delete(self, identity, key, cid):
        operation = f"conversation:delete:{cid}"
        body = {"conversation_id": str(cid)}

        def apply(c, p, o):
            old = self.receipt(c, o, key, operation, body)
            if old is None:
                self.active(c, o, cid)
                c.execute(
                    "DELETE FROM transaction_drafts WHERE conversation_id=%s AND "
                    "firebase_project_id=%s AND owner_uid=%s",
                    (cid, *o),
                )
                c.execute(
                    "DELETE FROM assistant_messages WHERE conversation_id=%s AND "
                    "firebase_project_id=%s AND owner_uid=%s",
                    (cid, *o),
                )
                c.execute(
                    "UPDATE assistant_conversations SET deleted_at=%s,title='Dihapus' "
                    "WHERE id=%s AND firebase_project_id=%s AND owner_uid=%s",
                    (datetime.now(UTC), cid, *o),
                )
                self.remember(c, o, key, operation, body, {"deleted_id": str(cid)})
            return AssistantResponse(financial_revision=p["financial_revision"], deleted_id=cid)

        return self.run(identity, apply)
