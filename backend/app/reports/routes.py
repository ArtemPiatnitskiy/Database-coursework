from typing import Literal

from fastapi import APIRouter

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID
from ..db import Pool, run
from . import service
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
