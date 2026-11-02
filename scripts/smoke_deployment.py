#!/usr/bin/env python3
"""Read-only HTTPS smoke. No tokens, account writes or response bodies in output."""

import argparse
import json
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def base_url(value):
    parsed = urlsplit(value)
    if (
        parsed.scheme != "https"
        or not parsed.hostname
        or parsed.username
        or parsed.password
        or parsed.query
        or parsed.fragment
        or parsed.path not in ("", "/")
    ):
        raise argparse.ArgumentTypeError("Use an HTTPS origin without credentials/path/query")
    return value.rstrip("/")


def probe(origin, path, expected_status, expected_body=None):
    request = Request(origin + path, headers={"Accept": "application/json"})
    try:
        response = build_opener(NoRedirect()).open(request, timeout=10)
    except HTTPError as error:
        response = error
    with response:
        if response.status != expected_status:
            raise ValueError("Unexpected HTTP status")
        payload = response.read(16385)
        if len(payload) > 16384:
            raise ValueError("Unexpected response size")
        data = json.loads(payload)
        if expected_body is not None and data != expected_body:
            raise ValueError("Unexpected health response")
        if expected_status == 401 and data.get("error", {}).get("code") != "UNAUTHENTICATED":
            raise ValueError("Unexpected authentication response")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", required=True, type=base_url)
    args = parser.parse_args()
    checks = (
        ("liveness", "/api/v1/health/live", 200, {"status": "alive"}),
        (
            "readiness",
            "/api/v1/health/ready",
            200,
            {"status": "ready", "dependencies": {"postgres": "up", "redis": "up"}},
        ),
        ("profile auth", "/api/v1/profile", 401, None),
        ("ledger auth", "/api/v1/transactions", 401, None),
    )
    failed = False
    for label, path, status, body in checks:
        try:
            probe(args.base_url, path, status, body)
        except Exception:
            # Exceptions/URLs/response bodies may contain runtime private details.
            print(f"FAIL: {label}")
            failed = True
        else:
            print(f"PASS: {label}")
    if failed:
        raise SystemExit(1)
    print("HTTPS/API/dependency/auth smoke passed; worker/device/UAT checks remain separate.")


if __name__ == "__main__":
    main()
