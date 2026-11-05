"""Explicit participant consent and transactional account purge with restore tombstones."""

from datetime import UTC, datetime
from threading import Lock
from uuid import uuid4

import firebase_admin
import psycopg
from firebase_admin import auth
from psycopg import sql

from app.core.database import database_connection
from app.core.errors import ApiError
from app.integrations.durable_budget import owner_hash
from app.integrations.firebase_credentials import admin_credential
from app.services.financial_explanation import NOTICE
from app.services.ledger import LedgerService


def account_lock(c, owner):
    c.execute("SELECT pg_advisory_xact_lock(hashtext(%s))", ("account:" + owner_hash(*owner),))


def ensure_not_deleted(c, owner):
    if c.execute(
        "SELECT 1 FROM account_deletions WHERE owner_hash=%s", (owner_hash(*owner),)
    ).fetchone():
        raise ApiError(
            410, "ACCOUNT_DELETED", "Akun sudah dihapus. Hubungi peneliti jika perlu bantuan."
        )


# Children first. Every SQL scope derives from the verified project + UID.
OWNED_TABLES = (
    "push_outbox",
    "warning_daily_runs",
    "push_devices",
    "warning_preferences",
    "warning_episodes",
    "transaction_drafts",
    "assistant_messages",
    "assistant_conversations",
    "planning_status",
    "financial_receipts",
    "participant_consents",
)


def purge_owner(c, owner):
    # Removing owner accounting cannot replenish the shared lifetime budget.
    c.execute("SELECT scope FROM provider_budget WHERE scope='openrouter' FOR UPDATE")
    retired = c.execute(
        "SELECT COALESCE(sum(COALESCE(actual,maximum)),0) "
        "FROM provider_reservations WHERE owner_hash=%s",
        (owner_hash(*owner),),
    ).fetchone()[0]
    c.execute(
        "UPDATE provider_budget SET retired_spend=retired_spend+%s WHERE scope='openrouter'",
        (retired,),
    )
    c.execute("DELETE FROM provider_reservations WHERE owner_hash=%s", (owner_hash(*owner),))
    for table in OWNED_TABLES:
        c.execute(
            sql.SQL("DELETE FROM {} WHERE firebase_project_id=%s AND owner_uid=%s").format(
                sql.Identifier(table)
            ),
            owner,
        )
    for table in ("occurrence_allocations", "occurrence_resolutions", "schedule_versions"):
        c.execute(
            sql.SQL(
                "DELETE FROM {} WHERE schedule_id IN (SELECT id FROM "
                "confirmed_schedules WHERE firebase_project_id=%s AND owner_uid=%s)"
            ).format(sql.Identifier(table)),
            owner,
        )
    for table in ("confirmed_schedules", "ledger_transactions", "account_profiles"):
        c.execute(
            sql.SQL("DELETE FROM {} WHERE firebase_project_id=%s AND owner_uid=%s").format(
                sql.Identifier(table)
            ),
            owner,
        )


class IdentityDeletion:
    def __init__(self, settings):
        self.settings = settings
        self._app = None
        self._lock = Lock()

    def delete(self, project, uid):
        if self.settings.auth_mode != "firebase":
            return self.settings.auth_mode == "disabled" and self.settings.app_env in {
                "test",
                "development",
            }
        if project != self.settings.firebase_project_id:
            return False
        try:
            with self._lock:
                if self._app is None:
                    self._app = firebase_admin.initialize_app(
                        credential=admin_credential(self.settings),
                        options={"projectId": project, "httpTimeout": 5},
                        name="hebat-delete-" + uuid4().hex,
                    )
            try:
                auth.revoke_refresh_tokens(uid, app=self._app)
                auth.delete_user(uid, app=self._app)
            except auth.UserNotFoundError:
                pass
            return True
        except Exception:
            return False

    def close(self):
        if self._app is not None:
            firebase_admin.delete_app(self._app)
            self._app = None


class AccountService(LedgerService):
    def logout(self, identity):
        """Only revoke delivery state. Declining consent never authorizes financial writes."""
        owner = (identity.project_id, identity.uid)
        try:
            with database_connection(self.settings) as c:
                c.execute(
                    "SELECT owner_uid FROM account_profiles WHERE "
                    "firebase_project_id=%s AND owner_uid=%s FOR UPDATE",
                    owner,
                )
                c.execute(
                    "UPDATE push_devices SET "
                    "permission='revoked',token=NULL,token_hash=NULL,revision=revision+1,updated_at=CURRENT_TIMESTAMP"
                    " WHERE firebase_project_id=%s AND owner_uid=%s AND "
                    "(permission<>'revoked' OR token IS NOT NULL)",
                    owner,
                )
                c.execute(
                    "UPDATE push_outbox SET "
                    "state='cancelled',completed_at=CURRENT_TIMESTAMP "
                    "WHERE firebase_project_id=%s AND owner_uid=%s AND "
                    "state='pending'",
                    owner,
                )
            return {"revoked": True}
        except psycopg.Error:
            raise ApiError(
                503, "LOGOUT_UNAVAILABLE", "Pencabutan perangkat belum terkonfirmasi."
            ) from None

    def notice(self, identity):
        def view(c, p, o):
            accepted = (
                c.execute(
                    "SELECT 1 FROM participant_consents WHERE firebase_project_id=%s AND "
                    "owner_uid=%s AND notice_version=%s",
                    (*o, self.settings.notice_version),
                ).fetchone()
                is not None
            )
            notice = self.settings.study_notice or (
                "Pratinjau lokal dengan data sintetis. AI mengusulkan draft; Anda "
                "mengonfirmasi transaksi. Layanan suara perangkat dapat memproses audio"
                " secara remote. Aplikasi tidak menyimpan audio permanen."
            )
            if self.settings.llm_fallback_model:
                notice += (
                    " Jika model utama tidak tersedia, teks dapat diproses oleh model cadangan "
                    "DeepSeek V4 Flash melalui OpenRouter dan DeepInfra. Jalur cadangan "
                    "diwajibkan Zero Data Retention (tanpa penyimpanan rutin prompt/respons); "
                    "ketentuan keselamatan dan hukum penyedia tetap berlaku. "
                    "Transaksi tetap memerlukan konfirmasi Anda."
                )
            return {
                "version": self.settings.notice_version,
                "notice": notice + NOTICE,
                "contact": self.settings.study_contact,
                "research_material_retention": self.settings.study_material_retention,
                "operational_retention": "Data operasional dan backup tim dihapus maksimal 30 "
                "hari setelah riset"
                " dinyatakan selesai. Penghapusan akun dapat diminta lebih awal.",
                "required": self.settings.app_env == "participant",
                "accepted": accepted,
                "llm_adapter": self.settings.llm_adapter,
                "push_adapter": self.settings.push_adapter,
            }

        return self.run(identity, view)

    def accept(self, identity, version):
        if version != self.settings.notice_version:
            raise ApiError(
                409, "NOTICE_CHANGED", "Pemberitahuan berubah. Muat ulang dan tinjau lagi."
            )

        def apply(c, p, o):
            c.execute(
                "INSERT INTO "
                "participant_consents(firebase_project_id,owner_uid,notice_version) "
                "VALUES (%s,%s,%s) ON CONFLICT DO NOTHING",
                (*o, version),
            )

        self.run(identity, apply)
        return self.notice(identity)

    def require_consent(self, identity):
        if self.settings.app_env != "participant":
            return
        try:
            with database_connection(self.settings) as c:
                o = (identity.project_id, identity.uid)
                ensure_not_deleted(c, o)
                if (
                    c.execute(
                        "SELECT 1 FROM participant_consents WHERE firebase_project_id=%s AND "
                        "owner_uid=%s AND notice_version=%s",
                        (*o, self.settings.notice_version),
                    ).fetchone()
                    is None
                ):
                    raise ApiError(
                        403,
                        "CONSENT_REQUIRED",
                        "Tinjau pemberitahuan peserta dan berikan persetujuan terlebih dahulu.",
                    )
        except psycopg.Error:
            raise ApiError(
                503, "ACCOUNT_UNAVAILABLE", "Status akun sementara tidak tersedia."
            ) from None

    def delete(self, identity, deletion):
        owner = (identity.project_id, identity.uid)
        digest = owner_hash(*owner)
        try:
            with database_connection(self.settings) as c:
                account_lock(c, owner)
                c.execute(
                    "SELECT owner_uid FROM account_profiles WHERE firebase_project_id=%s "
                    "AND owner_uid=%s FOR UPDATE",
                    owner,
                )
                c.execute(
                    "INSERT INTO "
                    "account_deletions(owner_hash,identity_project,identity_uid) VALUES "
                    "(%s,%s,%s) ON CONFLICT DO NOTHING",
                    (digest, *owner),
                )
                purge_owner(c, owner)
            removed = deletion.delete(*owner)
            if removed:
                with database_connection(self.settings) as c:
                    c.execute(
                        "UPDATE account_deletions SET "
                        "identity_project=NULL,identity_uid=NULL,identity_removed_at=%s WHERE "
                        "owner_hash=%s",
                        (datetime.now(UTC), digest),
                    )
            return {"deleted": True, "identity_cleanup_pending": not removed}
        except psycopg.Error:
            raise ApiError(
                503, "DELETE_UNAVAILABLE", "Penghapusan belum terkonfirmasi. Coba lagi."
            ) from None


def retry_identity_deletions(settings):
    deletion = IdentityDeletion(settings)
    try:
        with database_connection(settings) as c:
            rows = c.execute(
                "SELECT owner_hash,identity_project,identity_uid FROM account_deletions"
                " WHERE identity_uid IS NOT NULL LIMIT 100"
            ).fetchall()
        for digest, project, uid in rows:
            if deletion.delete(project, uid):
                with database_connection(settings) as c:
                    c.execute(
                        "UPDATE account_deletions SET "
                        "identity_project=NULL,identity_uid=NULL,identity_removed_at=CURRENT_TIMESTAMP"
                        " WHERE owner_hash=%s",
                        (digest,),
                    )
    finally:
        deletion.close()


def purge_due_study(settings, now=None):
    """No date is inferred. The research owner explicitly declares completion first."""
    now = now or datetime.now(UTC)
    with database_connection(settings) as c:
        due = c.execute(
            "SELECT 1 FROM study_lifecycle WHERE firebase_project_id=%s AND purge_after<=%s",
            (settings.firebase_project_id, now),
        ).fetchone()
        owners = (
            c.execute(
                "SELECT owner_uid FROM account_profiles WHERE firebase_project_id=%s",
                (settings.firebase_project_id,),
            ).fetchall()
            if due
            else []
        )
    deletion = IdentityDeletion(settings)
    try:
        from app.integrations.identity import Identity

        for (uid,) in owners:
            AccountService(settings).delete(Identity(settings.firebase_project_id, uid), deletion)
    finally:
        deletion.close()
    return len(owners)
