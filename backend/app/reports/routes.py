from typing import Literal

from typing import Annotated
from fastapi import APIRouter, Query, HTTPException

from ..administration.service import AccountService
from ..core.schemas import Timestamp, QueryID
from ..core.validation import validate_history_period
from ..db import fetch_page

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID
from ..db import Pool, run
from . import queries, service
from .schemas import ProjectAdministration, RoleUsage

router = APIRouter(tags=["Отчёты"], responses=error_responses())


@router.get("/reports/project-administration", operation_id="project_administration_report",
            summary="Администрирование проектов", response_model=Page[ProjectAdministration])
async def project_administration_report(pool: Pool, actor: Actor, limit: Limit = 50, offset: Offset = 0):
    return await run(pool, lambda conn: service.project_administration_report(conn, actor, limit, offset), read_only=True)


@router.get("/projects/{project_id}/reports/role-usage", operation_id="role_usage_report",
            summary="Доступ к документам по ролям проекта",
            description="Для каждой роли показано число документов для чтения, редактирования и общее число доступных документов. Документ с обоими правами учитывается в общем числе один раз.",
            response_model=Page[RoleUsage], responses=error_responses(404))
async def role_usage(pool: Pool, project_id: PathID, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                     sort: Literal["role_id", "-accessible_documents"] = "role_id"):
    return await run(
        pool, lambda conn: service.role_usage(conn, actor, project_id, limit, offset, sort), read_only=True,
    )


@router.get("/projects/{project_id}/reports/roles/{kind}", summary="Назначения и заявки проекта")
async def role_report(
    pool: Pool, actor: Actor, project_id: PathID,
    kind: Literal["history", "current", "monthly", "pending", "slow"],
    limit: Limit = 50, offset: Offset = 0, employee_id: QueryID = None,
    action: Literal["grant", "revoke"] | None = None,
    start: Annotated[Timestamp | None, Query(alias="from")] = None,
    end: Annotated[Timestamp | None, Query(alias="to")] = None,
):
    validate_history_period(start, end)

    async def read(conn):
        scope = AccountService(conn)
        await scope.require_scope(actor, project_id)
        if not await scope.queries.project_exists(project_id):
            raise HTTPException(404, "Проект не найден")
        query, order = queries.ROLE_REPORTS[kind]
        params = [project_id]
        if kind != "monthly":
            params.extend([start, end])
        if kind in ("history", "current", "pending"):
            column = {"history": "changed_at", "current": "assigned_at", "pending": "submitted_at"}[kind]
            query += f"""
                AND ($2::timestamptz IS NULL OR a.{column} >= $2)
                AND ($3::timestamptz IS NULL OR a.{column} < $3)
                AND ($4::bigint IS NULL OR a.employee_id=$4)
            """
            params.append(employee_id)
        if kind == "history":
            params.append(action)
        return await fetch_page(conn, query, params,
                                order, limit, offset)

    return await run(pool, read, read_only=True)


@router.get("/reports/admin-monthly", summary="Выдача и отзыв административных полномочий")
async def admin_monthly(
    pool: Pool, actor: Actor, limit: Limit = 50, offset: Offset = 0,
    project_id: QueryID = None,
    start: Annotated[Timestamp | None, Query(alias="from")] = None,
    end: Annotated[Timestamp | None, Query(alias="to")] = None,
):
    validate_history_period(start, end)

    async def read(conn):
        await AccountService(conn).require_scope(actor)
        return await fetch_page(conn, queries.ADMIN_MONTHLY, (project_id, start, end),
                                "month_start DESC, admin_role_code", limit, offset)

    return await run(pool, read, read_only=True)
