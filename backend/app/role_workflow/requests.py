from typing import Literal

from fastapi import APIRouter

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID, QueryID
from ..db import Pool, run
from . import queries, service
from .schemas import DecisionInput, DecisionResult, RoleRequest, RoleRequestInput, RequestStatus


router = APIRouter(tags=["Заявки и назначения проектных ролей"], responses=error_responses())


RequestSort = Literal["-submitted_at", "submitted_at"]


@router.post("/role-requests", operation_id="request_submit", status_code=201,
             response_model=RoleRequest, responses=error_responses(404, 409))
async def submit_request(pool: Pool, body: RoleRequestInput, actor: Actor):
    return await run(pool, lambda conn: service.submit(conn, actor, body), serializable=True)


@router.post("/role-requests/{request_id}/decision", operation_id="request_decide",
             response_model=DecisionResult, responses=error_responses(404, 409))
async def decide_request(pool: Pool, request_id: PathID, body: DecisionInput, actor: Actor):
    return await run(pool, lambda conn: service.decide(conn, actor, request_id, body), serializable=True)


@router.get("/me/role-requests", operation_id="my_requests", response_model=Page[RoleRequest])
async def my_requests(pool: Pool, actor: Actor, project_id: QueryID = None, status: RequestStatus | None = None,
                      limit: Limit = 50, offset: Offset = 0, sort: RequestSort = "-submitted_at"):
    return await run(
        pool, lambda conn: queries.list_requests(conn, project_id, actor, status, limit, offset, sort), read_only=True,
    )


@router.get("/projects/{project_id}/role-requests", operation_id="request_list",
            response_model=Page[RoleRequest], responses=error_responses(404))
async def project_requests(pool: Pool, project_id: PathID, actor: Actor, status: RequestStatus | None = None,
                           limit: Limit = 50, offset: Offset = 0, sort: RequestSort = "-submitted_at"):
    return await run(
        pool, lambda conn: service.list_project_requests(conn, actor, project_id, status, limit, offset, sort), read_only=True,
    )
