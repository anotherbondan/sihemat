from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from threading import Event
from uuid import uuid4

import pytest
from celery.contrib.testing.worker import start_worker
from celery.signals import task_postrun
from test_notifications import RecordingPush, breach, configure, rows

from app.core.database import database_connection
from app.services.notifications import WIB, next_daytime
from app.services.warning_jobs import due_owners, run_owner
from app.worker import create_worker

pytestmark = pytest.mark.integration


def test_daily_08_wib_latest_state_duplicates_and_absent_owner(account_database):
    owner, ledger, now, _, _ = configure(account_database)
    local = now.astimezone(WIB)
    eight = datetime.combine(local.date(), datetime.min.time(), WIB) + timedelta(hours=8)
    adapter = RecordingPush()
    assert due_owners(account_database, eight - timedelta(seconds=1)) == []
    assert due_owners(account_database, eight) == [(owner.project_id, owner.uid)]
    assert due_owners(account_database, eight, after=(owner.project_id, owner.uid)) == []
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(
            pool.map(
                lambda _: run_owner(account_database, owner.project_id, owner.uid, adapter, eight),
                range(3),
            )
        )
    assert due_owners(account_database, eight) == []
    assert due_owners(account_database, eight + timedelta(days=1)) == [
        (owner.project_id, owner.uid)
    ]
    breach(owner, ledger, now)
    when = next_daytime(now) + timedelta(seconds=2)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(
            pool.map(
                lambda _: run_owner(account_database, owner.project_id, owner.uid, adapter, when),
                range(3),
            )
        )
    assert len(adapter.calls) == 1 and rows(account_database)[0][1] == "simulated"
    assert run_owner(account_database, owner.project_id, "deleted-synthetic", adapter, when) == 0
    with database_connection(account_database) as c:
        assert c.execute("SELECT count(*) FROM warning_daily_runs").fetchone()[0] == 1
        assert (
            c.execute(
                "SELECT 1 FROM account_profiles WHERE owner_uid=%s", ("deleted-synthetic",)
            ).fetchone()
            is None
        )


def test_real_celery_worker_redis_owner_job_and_single_beat_entry(account_database):
    owner, ledger, now, _, _ = configure(account_database)
    breach(owner, ledger, now)
    # Make daily refresh eligible regardless of clock without waiting for quiet hours.
    with database_connection(account_database) as c:
        c.execute("DELETE FROM warning_daily_runs")
    app = create_worker(account_database)
    queue = "hebat-synthetic-" + uuid4().hex
    app.conf.task_default_queue = queue
    assert list(app.conf.beat_schedule) == ["warning-maintenance"]
    assert app.conf.beat_schedule["warning-maintenance"]["schedule"] == 60.0
    try:
        with start_worker(
            app,
            pool="solo",
            concurrency=1,
            perform_ping_check=False,
            queues=[queue],
            loglevel="CRITICAL",
            shutdown_timeout=10,
        ):
            completed = Event()

            def record(sender=None, **kwargs):
                if sender.name == "hebat.warning_owner":
                    completed.set()

            task_postrun.connect(record, weak=False)
            try:
                app.tasks["hebat.warning_owner"].apply_async(
                    args=[owner.project_id, owner.uid], argsrepr="(<synthetic owner>)", queue=queue
                )
                assert completed.wait(10), "Real broker task did not complete"
                with database_connection(account_database) as c:
                    daily = c.execute("SELECT evaluated_on FROM warning_daily_runs").fetchone()
                assert now.astimezone(WIB).hour < 8 or daily is not None
            finally:
                task_postrun.disconnect(record)
    finally:
        app.close()
