import hashlib
import json
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Response

from app.core.errors import ApiError, ErrorResponse
from app.integrations.identity import Identity
from app.services.ledger import LedgerService
from app.services.warnings import WarningPreferences, list_warnings, recompute


def warning_router(settings, current_identity):
    service = LedgerService(settings)
    owner = Annotated[Identity, Depends(current_identity)]
    key = Annotated[str, Header(alias="Idempotency-Key", min_length=1, max_length=128)]
    router = APIRouter(
        prefix="/api/v1", responses={s: {"model": ErrorResponse} for s in (401, 409, 422, 503)}
    )

    @router.get("/warnings")
    def warnings(identity: owner):
        return service.run(identity, lambda c, p, o: list_warnings(c, p, o))

    @router.patch("/warning-preferences")
    def preferences(
        body: WarningPreferences, identity: owner, operation_key: key, response: Response
    ):
        body.validate_types()
        payload = body.model_dump(mode="json")
        digest = hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()

        def apply(c, p, o):
            receipt = c.execute(
                "SELECT operation, body_hash, result FROM financial_receipts "
                "WHERE firebase_project_id=%s AND owner_uid=%s AND operation_key=%s",
                (*o, operation_key),
            ).fetchone()
            if receipt:
                if receipt["operation"] != "warning-preferences" or receipt["body_hash"] != digest:
                    raise ApiError(409, "KEY_CONFLICT", "Kunci operasi telah digunakan.")
                return receipt["result"]
            if body.expected_revision != p["financial_revision"]:
                raise ApiError(409, "REVISION_STALE", "Data berubah. Muat ulang dan tinjau lagi.")
            from psycopg.types.json import Jsonb

            updated = c.execute(
                "UPDATE account_profiles SET warning_preferences=%s, "
                "financial_revision=financial_revision+1 WHERE firebase_project_id=%s "
                "AND owner_uid=%s RETURNING *",
                (Jsonb({"enabled_types": body.enabled_types, "push_opt_in": body.push_opt_in}), *o),
            ).fetchone()
            recompute(c, updated, o)
            result = {
                "financial_revision": updated["financial_revision"],
                "preferences": body.model_dump(exclude={"expected_revision"}),
            }
            c.execute(
                "INSERT INTO financial_receipts "
                "(firebase_project_id,owner_uid,operation_key,operation,body_hash,result) "
                "VALUES (%s,%s,%s,%s,%s,%s)",
                (*o, operation_key, "warning-preferences", digest, Jsonb(result)),
            )
            return result

        return service.run(identity, apply)

    return router
