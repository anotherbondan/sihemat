from datetime import date
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Response

from app.core.errors import ErrorResponse
from app.integrations.identity import Identity
from app.services.planning import (
    OccurrencePage,
    PlanningMutation,
    PlanningPage,
    PlanningService,
    SchedulePage,
)
from app.services.planning_domain import (
    AllocationsInput,
    PlanningInput,
    Projection,
    ProjectionInput,
    ResolutionInput,
    ScheduleInput,
    Simulation,
    SimulationInput,
)


def planning_router(settings, current_identity):
    service = PlanningService(settings)
    owner = Annotated[Identity, Depends(current_identity)]
    key = Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=1, max_length=128, pattern=r"^[A-Za-z0-9_-]+$"),
    ]

    def no_store(response: Response):
        response.headers["Cache-Control"] = "no-store"

    router = APIRouter(
        prefix="/api/v1",
        dependencies=[Depends(no_store)],
        responses={s: {"model": ErrorResponse} for s in (401, 403, 404, 409, 422, 503)},
    )

    @router.get("/schedules", response_model=SchedulePage)
    def schedules(
        identity: owner, cursor: UUID | None = None, limit: Annotated[int, Query(ge=1, le=100)] = 50
    ):
        return service.schedules(identity, cursor, limit)

    @router.post("/schedules", response_model=PlanningMutation)
    def create(body: ScheduleInput, identity: owner, operation_key: key):
        return service.mutate(identity, operation_key, "schedule:create", body)

    @router.get("/schedules/{sid}", response_model=PlanningMutation)
    def schedule(sid: UUID, identity: owner):
        return service.run(
            identity,
            lambda c, p, o: PlanningMutation(
                financial_revision=p["financial_revision"], schedule=service.schedule(c, o, sid)
            ),
        )

    @router.patch("/schedules/{sid}", response_model=PlanningMutation)
    def update(sid: UUID, body: ScheduleInput, identity: owner, operation_key: key):
        return service.mutate(identity, operation_key, f"schedule:update:{sid}", body, sid)

    @router.delete("/schedules/{sid}", response_model=PlanningMutation)
    def stop(
        sid: UUID,
        identity: owner,
        operation_key: key,
        expected_revision: Annotated[int, Query(ge=0)],
    ):
        return service.mutate(
            identity, operation_key, f"stop:{sid}", {"expected_revision": expected_revision}, sid
        )

    @router.get("/occurrences", response_model=OccurrencePage)
    def occurrences(
        identity: owner,
        start: date,
        end: date,
        cursor: Annotated[int, Query(ge=0)] = 0,
        limit: Annotated[int, Query(ge=1, le=100)] = 50,
    ):
        return service.occurrences(identity, start, end, cursor, limit)

    @router.put("/schedules/{sid}/occurrences/{on}", response_model=PlanningMutation)
    def resolve(sid: UUID, on: date, body: ResolutionInput, identity: owner, operation_key: key):
        return service.mutate(identity, operation_key, f"resolve:{sid}:{on}", body, sid, on)

    @router.get("/planning-status", response_model=PlanningPage)
    def planning(identity: owner):
        return service.planning(identity)

    @router.put("/planning-status", response_model=PlanningMutation)
    def coverage(body: PlanningInput, identity: owner, operation_key: key):
        return service.mutate(identity, operation_key, "planning", body)

    @router.get("/transactions/{item_id}/allocations", response_model=PlanningMutation)
    def allocations(item_id: UUID, identity: owner):
        return service.allocations(identity, item_id)

    @router.put("/transactions/{item_id}/allocations", response_model=PlanningMutation)
    def allocate(item_id: UUID, body: AllocationsInput, identity: owner, operation_key: key):
        return service.mutate(identity, operation_key, f"allocations:{item_id}", body, item_id)

    @router.post("/projections", response_model=Projection)
    def project(body: ProjectionInput, identity: owner):
        return service.project(identity, body)

    @router.post("/simulations", response_model=Simulation)
    def simulate(body: SimulationInput, identity: owner):
        return service.project(identity, body)

    return router
