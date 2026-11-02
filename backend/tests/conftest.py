from uuid import uuid4

import pytest
from psycopg import sql

from app.core.database import database_connection
from app.core.settings import Settings
from app.migrate import migrate


@pytest.fixture
def account_database():
    schema = "hebat_m1_test_" + uuid4().hex
    settings = Settings(
        app_env="test",
        auth_mode="disabled",
        database_schema=schema,
        llm_adapter="fake",
        stt_adapter="fake",
        push_adapter="fake",
        firebase_allowed_uids="",
        firebase_auth_emulator_host="",
    )
    migrate(settings)
    try:
        yield settings
    finally:
        assert schema.startswith("hebat_m1_test_") and len(schema) == 46
        with database_connection(Settings()) as connection:
            connection.execute(sql.SQL("DROP SCHEMA {} CASCADE").format(sql.Identifier(schema)))


def pytest_addoption(parser):
    parser.addoption("--run-integration", action="store_true", default=False)
    parser.addoption("--run-auth-emulator", action="store_true", default=False)


def pytest_collection_modifyitems(config, items):
    for item in items:
        if "integration" in item.keywords and not config.getoption("--run-integration"):
            item.add_marker(pytest.mark.skip(reason="Use --run-integration with real DB/Redis"))
        if "auth_emulator" in item.keywords and not config.getoption("--run-auth-emulator"):
            item.add_marker(
                pytest.mark.skip(reason="Use --run-auth-emulator with Firebase emulator")
            )
