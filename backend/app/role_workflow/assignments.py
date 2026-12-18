from typing import Annotated, Literal

from fastapi import APIRouter, Query, Response

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID, QueryID, RequestText
from ..db import Pool, run
from . import service
from .schemas import GrantInput, RoleAssignment


router = APIRouter(tags=["Заявки и назначения проектных ролей"], responses=error_responses())


AssignmentSort = Literal["-assigned_at", "assigned_at"]


@router.post("/role-assignments", operation_id="role_grant", status_code=201,
             response_model=RoleAssignment, responses=error_responses(404, 409))
async def grant_role(pool: Pool, body: GrantInput, actor: Actor):
    return await run(pool, lambda conn: service.grant(conn, actor, body), serializable=True)


@router.delete("/role-assignments/{assignment_id}", operation_id="role_revoke",
               status_code=204, responses=error_responses(404))
async def revoke_role(pool: Pool, assignment_id: PathID, basis: Annotated[RequestText, Query()], actor: Actor):
    await run(pool, lambda conn: service.revoke(conn, actor, assignment_id, basis), serializable=True)
    return Response(status_code=204)


@router.get("/projects/{project_id}/role-assignments", operation_id="assignment_list",
            response_model=Page[RoleAssignment], responses=error_responses(404))
async def project_assignments(pool: Pool, project_id: PathID, actor: Actor, employee_id: QueryID = None,
                              active: bool | None = None, limit: Limit = 50, offset: Offset = 0,
                              sort: AssignmentSort = "-assigned_at"):
    return await run(
        pool, lambda conn: service.list_project_assignments(conn, actor, project_id, employee_id, active, limit, offset, sort),
        read_only=True,
    )
