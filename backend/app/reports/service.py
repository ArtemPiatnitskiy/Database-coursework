from fastapi import HTTPException

from ..administration.service import AccountService
from ..core.errors import MESSAGES
from . import queries


async def project_administration_report(conn, actor, limit, offset):
    await AccountService(conn).require_scope(actor)
    return await queries.project_administration_report(conn, actor, limit, offset)


async def role_usage(conn, actor, project_id, limit, offset, sort):
    scope = AccountService(conn)
    await scope.require_scope(actor, project_id)
    if not await scope.queries.project_exists(project_id):
        raise HTTPException(404, MESSAGES[404])
    return await queries.role_usage(conn, project_id, limit, offset, sort)
