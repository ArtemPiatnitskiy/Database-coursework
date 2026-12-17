from typing import Literal

from fastapi import APIRouter, Response

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID, QueryID
from ..db import Pool, run
from .queries import AccountQueries
from .schemas import (
    AdminAssignment, AdminAssignmentListItem, AdminInput, Employee, EmployeeInput,
    Member, MemberInput, MemberListItem, Project, ProjectInput,
)
from .service import AccountService


router = APIRouter(tags=["Учёт и администрирование"], responses=error_responses())


@router.post("/employees", operation_id="employee_create", status_code=201, response_model=Employee)
async def create_employee(pool: Pool, body: EmployeeInput, actor: Actor):
    return await run(pool, lambda conn: AccountQueries(conn).create_employee(actor, body.full_name))


@router.patch("/employees/{employee_id}", operation_id="employee_rename",
              response_model=Employee, responses=error_responses(404))
async def rename_employee(pool: Pool, employee_id: PathID, body: EmployeeInput, actor: Actor):
    return await run(pool, lambda conn: AccountQueries(conn).rename_employee(actor, employee_id, body.full_name))


@router.post("/projects", operation_id="project_create", status_code=201,
             response_model=Project, responses=error_responses(409))
async def create_project(pool: Pool, body: ProjectInput, actor: Actor):
    return await run(pool, lambda conn: AccountQueries(conn).create_project(actor, body.name))


@router.patch("/projects/{project_id}", operation_id="project_rename",
              response_model=Project, responses=error_responses(404, 409))
async def rename_project(pool: Pool, project_id: PathID, body: ProjectInput, actor: Actor):
    return await run(pool, lambda conn: AccountQueries(conn).rename_project(actor, project_id, body.name))


@router.post("/projects/{project_id}/members", operation_id="member_add", status_code=201,
             response_model=Member, responses=error_responses(404, 409))
async def add_member(pool: Pool, project_id: PathID, body: MemberInput, actor: Actor):
    return await run(pool, lambda conn: AccountQueries(conn).add_member(actor, project_id, body.employee_id))


@router.post("/admin-assignments", operation_id="admin_grant", status_code=201,
             response_model=AdminAssignment, responses=error_responses(404, 409))
async def grant_admin(pool: Pool, body: AdminInput, actor: Actor):
    return await run(
        pool, lambda conn: AccountQueries(conn).grant_admin(
            actor, body.employee_id, body.admin_role, body.project_id,
        ), serializable=True,
    )


@router.delete("/admin-assignments/{admin_assignment_id}", operation_id="admin_revoke",
               status_code=204, responses=error_responses(404))
async def revoke_admin(pool: Pool, admin_assignment_id: PathID, actor: Actor):
    await run(pool, lambda conn: AccountService(conn).revoke_admin(actor, admin_assignment_id), serializable=True)
    return Response(status_code=204)


@router.delete("/employees/{employee_id}", operation_id="employee_delete",
               status_code=204, responses=error_responses(404))
async def delete_employee(pool: Pool, employee_id: PathID, actor: Actor):
    await run(pool, lambda conn: AccountQueries(conn).delete_employee(actor, employee_id), serializable=True)
    return Response(status_code=204)


@router.delete("/projects/{project_id}", operation_id="project_delete",
               status_code=204, responses=error_responses(404))
async def delete_project(pool: Pool, project_id: PathID, actor: Actor):
    await run(pool, lambda conn: AccountQueries(conn).delete_project(actor, project_id), serializable=True)
    return Response(status_code=204)


@router.delete("/projects/{project_id}/members/{member_id}", operation_id="member_remove",
               status_code=204, responses=error_responses(404))
async def remove_member(pool: Pool, project_id: PathID, member_id: PathID, actor: Actor):
    await run(pool, lambda conn: AccountQueries(conn).remove_member(actor, project_id, member_id), serializable=True)
    return Response(status_code=204)


@router.get("/employees", operation_id="employee_list", response_model=Page[Employee])
async def list_employees(pool: Pool, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                   sort: Literal["employee_id", "full_name"] = "employee_id"):
    return await run(pool, lambda conn: AccountService(conn).list_employees(actor, limit, offset, sort), read_only=True)


@router.get("/projects", operation_id="project_list", response_model=Page[Project])
async def list_projects(pool: Pool, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                  sort: Literal["project_id", "name"] = "project_id"):
    return await run(pool, lambda conn: AccountService(conn).list_projects(actor, limit, offset, sort), read_only=True)


@router.get("/admin-assignments", operation_id="admin_list", response_model=Page[AdminAssignmentListItem])
async def list_admin(pool: Pool, actor: Actor, project_id: QueryID = None, employee_id: QueryID = None,
               active: bool | None = None, limit: Limit = 50, offset: Offset = 0,
               sort: Literal["-assigned_at", "assigned_at"] = "-assigned_at"):
    return await run(
        pool, lambda conn: AccountService(conn).list_admin(actor, project_id, employee_id, active, limit, offset, sort),
        read_only=True,
    )


@router.get("/projects/{project_id}/members", operation_id="member_list",
            response_model=Page[MemberListItem], responses=error_responses(404))
async def list_members(pool: Pool, project_id: PathID, actor: Actor, employee_id: QueryID = None,
                 limit: Limit = 50, offset: Offset = 0, sort: Literal["member_id"] = "member_id"):
    return await run(
        pool, lambda conn: AccountService(conn).list_members(actor, project_id, employee_id, limit, offset),
        read_only=True,
    )
