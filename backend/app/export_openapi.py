"""Export/check the actual runtime schema, separate from future design APIs."""

import argparse
import json

from app.core.settings import ROOT, Settings
from app.main import create_app


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    settings = Settings(
        _env_file=None,
        app_env="test",
        auth_mode="disabled",
        llm_adapter="fake",
        stt_adapter="fake",
        push_adapter="fake",
    )
    schema = create_app(settings).openapi()
    target = ROOT / "contracts/openapi-runtime-v0.2.json"
    if args.check:
        if json.loads(target.read_text(encoding="utf-8")) != schema:
            raise SystemExit("Runtime OpenAPI is stale; run python -m app.export_openapi")
        print("PASS: runtime OpenAPI matches versioned contract")
    else:
        target.write_text(json.dumps(schema, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
