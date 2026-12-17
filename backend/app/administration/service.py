import asyncpg
from fastapi import HTTPException

from .queries import AccountQueries




class AccountService:
    """Сценарии, которым нужны несколько запросов или прикладное решение."""

    def __init__(self, conn: asyncpg.Connection):
        self.conn = conn
        self.queries = AccountQueries(conn)

    async def require_scope(self, actor, project_id=None, *, any_project=False):
        global_admin, project_admin = await self.queries.admin_scope(
            actor, project_id, any_project=any_project,
        )
        if not (global_admin or project_admin):
            raise HTTPException(403, "Недостаточно полномочий")
        return global_admin

    async def revoke_admin(self, actor, assignment_id):
        await self.require_scope(actor)
        await self.queries.revoke_admin(actor, assignment_id)

    async def list_employees(self, actor, limit, offset, sort):
        await self.require_scope(actor)
        return await self.queries.list_employees(actor, limit, offset, sort)

    async def list_projects(self, actor, limit, offset, sort):
        global_admin = await self.require_scope(actor, any_project=True)
        return await self.queries.list_projects(actor, limit, offset, sort, global_admin=global_admin)

    async def list_admin(self, actor, project_id, employee_id, active, limit, offset, sort):
        await self.require_scope(actor)
        return await self.queries.list_admin(actor, project_id, employee_id, active, limit, offset, sort)

    async def list_members(self, actor, project_id, employee_id, limit, offset):
        await self.require_scope(actor, project_id)
        if not await self.queries.project_exists(project_id):
            raise HTTPException(404, "Проект не найден")
        return await self.queries.list_members(actor, project_id, employee_id, limit, offset)
