"""Network-free validator for the checked-in draft contract's JSON Schema subset.

Unsupported validation keywords fail closed; this is not a general schema engine.
Never include untrusted values or validation exceptions in logs/errors.
"""

import json
import re
from datetime import date
from functools import lru_cache

from app.core.settings import ROOT
from app.services.assistant_models import Extraction


class InvalidDraft(ValueError):
    def __init__(self):
        super().__init__("Invalid advisory draft")


@lru_cache(maxsize=1)
def draft_schema():
    return json.loads(
        (ROOT / "contracts/transaction-draft.schema.json").read_text(encoding="utf-8")
    )


def validate_schema(value, schema):
    """Enforce every validation keyword used by transaction-draft.schema.json."""
    supported = {
        "$schema",
        "$id",
        "$comment",
        "title",
        "type",
        "additionalProperties",
        "required",
        "properties",
        "const",
        "enum",
        "anyOf",
        "items",
        "minItems",
        "maxItems",
        "uniqueItems",
        "minLength",
        "maxLength",
        "pattern",
        "format",
    }
    if set(schema) - supported:
        raise InvalidDraft()
    if "anyOf" in schema:
        for option in schema["anyOf"]:
            try:
                validate_schema(value, option)
                break
            except InvalidDraft:
                pass
        else:
            raise InvalidDraft()
    types = {"object": dict, "array": list, "string": str, "null": type(None)}
    if "type" in schema and type(value) is not types.get(schema["type"]):
        raise InvalidDraft()
    if "const" in schema and value != schema["const"]:
        raise InvalidDraft()
    if "enum" in schema and value not in schema["enum"]:
        raise InvalidDraft()
    if isinstance(value, dict):
        properties = schema.get("properties", {})
        if set(schema.get("required", [])) - set(value):
            raise InvalidDraft()
        if schema.get("additionalProperties") is False and set(value) - set(properties):
            raise InvalidDraft()
        for key in value.keys() & properties.keys():
            validate_schema(value[key], properties[key])
    if isinstance(value, list):
        if not schema.get("minItems", 0) <= len(value) <= schema.get("maxItems", len(value)):
            raise InvalidDraft()
        if schema.get("uniqueItems") and any(v in value[:i] for i, v in enumerate(value)):
            raise InvalidDraft()
        for item in value:
            if "items" in schema:
                validate_schema(item, schema["items"])
    if isinstance(value, str):
        if not schema.get("minLength", 0) <= len(value) <= schema.get("maxLength", len(value)):
            raise InvalidDraft()
        if "pattern" in schema and re.search(schema["pattern"], value) is None:
            raise InvalidDraft()
        if "format" in schema:
            if schema["format"] != "date" or not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", value):
                raise InvalidDraft()
            try:
                date.fromisoformat(value)
            except ValueError:
                raise InvalidDraft() from None


def validate_draft(raw) -> Extraction:
    try:
        validate_schema(raw, draft_schema())
        return Extraction.model_validate(raw)
    except Exception:
        raise InvalidDraft() from None
