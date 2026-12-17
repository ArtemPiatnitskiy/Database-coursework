import asyncpg
from fastapi import HTTPException

from .account_queries import AccountQueries


def validate_history_period(start, end):
    if start is not None and end is not None and start >= end:
        raise HTTPException(422, "Начало периода должно быть раньше конца")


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

    async def grant_admin(self, actor, employee_id, role, project_id, *, repeat_ok):
        try:
            # Точка отката позволяет прочитать существующее назначение после конфликта.
            async with self.conn.transaction():
                assignment = await self.queries.grant_admin(actor, employee_id, role, project_id)
        except asyncpg.UniqueViolationError as exc:
            if not repeat_ok or exc.constraint_name != "admin_assignments_pair":
                raise
            assignment = await self.queries.admin_by_scope(employee_id, project_id)
            if assignment is None:
                # Конкурирующая выдача может быть ещё не видна в снимке транзакции.
                raise asyncpg.SerializationError("Concurrent administrative grant") from exc
            if assignment.admin_role != role:
                raise
            return assignment, False
        return assignment, True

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

    async def project_administration_report(self, actor, limit, offset):
        await self.require_scope(actor)
        return await self.queries.project_administration_report(actor, limit, offset)
