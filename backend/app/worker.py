"""One Beat entry; wrappers contain no financial arithmetic or provider data."""

from urllib.parse import quote

from celery import Celery

from app.core.settings import Settings
from app.integrations.providers import configured_providers
from app.services.accounts import purge_due_study, retry_identity_deletions
from app.services.warning_jobs import due_owners, run_owner


def create_worker(settings=None):
    settings = settings or Settings()
    providers = configured_providers(settings)
    broker = (
        settings.redis_url.get_secret_value()
        if settings.redis_url
        else f"redis://{quote(settings.redis_host, safe='')}:{settings.redis_port}/1"
    )
    app = Celery("hebat", broker=broker)
    app.conf.update(
        task_serializer="json",
        accept_content=["json"],
        result_serializer="json",
        task_ignore_result=True,
        task_store_errors_even_if_ignored=False,
        task_default_queue="hebat-warnings",
        timezone="Asia/Jakarta",
        enable_utc=True,
        worker_prefetch_multiplier=1,
        worker_send_task_events=False,
        task_send_sent_event=False,
        broker_connection_retry_on_startup=True,
        beat_schedule={"warning-maintenance": {"task": "hebat.warning_tick", "schedule": 60.0}},
    )

    @app.task(name="hebat.warning_tick", ignore_result=True, shared=False)
    def tick():
        purge_due_study(settings)
        retry_identity_deletions(settings)
        after = None
        while True:
            owners = due_owners(settings, after=after)
            if not owners:
                return
            for project, uid in owners:
                owner_job.apply_async(args=[project, uid], argsrepr="(<owner identifiers>)")
            after = owners[-1]

    @app.task(name="hebat.warning_owner", ignore_result=True, shared=False)
    def owner_job(project_id, uid):
        run_owner(settings, project_id, uid, providers.push)

    return app


app = create_worker()
