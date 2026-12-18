import re

import asyncpg
from fastapi import HTTPException

from ..core.errors import MESSAGES
from . import queries
from .schemas import DecisionResult


async def require_project_scope(conn, actor, project_id):
    if not await queries.can_manage_assignments(conn, actor, project_id):
        raise HTTPException(403, MESSAGES[403])
    if not await queries.project_exists(conn, project_id):
        raise HTTPException(404, MESSAGES[404])


async def list_project_requests(conn, actor, project_id, status, limit, offset, sort):
    await require_project_scope(conn, actor, project_id)
    return await queries.list_requests(conn, project_id, None, status, limit, offset, sort)


async def submit(conn, actor, body):
    try:
        request_id = await queries.submit(conn, actor, body)
    except asyncpg.RaiseError as exc:
        # У команд пока нет отдельных SQLSTATE для предметных ошибок.
        if exc.message in {
            f"Сотрудник {actor} не найден в проекте {body.project_id}",
            f"Роль {body.role_id} не найдена в проекте {body.project_id}",
        }:
            raise HTTPException(404, MESSAGES[404]) from exc
        if re.fullmatch(r"Роль уже выдана участнику [0-9]+", exc.message):
            raise HTTPException(409, "Роль уже назначена") from exc
        raise
    return await queries.read_request(conn, request_id)


async def decide(conn, actor, request_id, body):
    approve = body.decision == "approved"
    try:
        await queries.decide(conn, actor, request_id, approve, body.comment)
    except asyncpg.RaiseError as exc:
        if exc.message == f"Заявка {request_id} уже обработана":
            raise HTTPException(409, "Заявка уже рассмотрена или отменена") from exc
        if approve and re.fullmatch(r"Роль [0-9]+ уже выдана участнику проекта [0-9]+", exc.message):
            raise HTTPException(409, "Роль уже назначена") from exc
        raise
    except asyncpg.UniqueViolationError as exc:
        if approve and exc.constraint_name == "role_assignments_pair":
            raise HTTPException(409, "Роль уже назначена") from exc
        raise

    request = await queries.read_request(conn, request_id)
    assignment = None
    if approve:
        assignment = await queries.read_assignment_for_request(conn, request_id)
    return DecisionResult(request=request, assignment=assignment)


async def grant(conn, actor, body):
    project_id = await queries.member_project(conn, body.member_id)
    if project_id != body.project_id:
        raise HTTPException(404, MESSAGES[404])

    try:
        await queries.grant(conn, actor, body)
    except asyncpg.RaiseError as exc:
        if exc.message == f"Сотрудник {actor} не имеет полномочий для управления проектом {project_id}":
            raise HTTPException(403, MESSAGES[403]) from exc
        if exc.message == f"Роль {body.role_id} не найдена в проекте {project_id}":
            raise HTTPException(404, MESSAGES[404]) from exc
        if exc.message == "Роль уже выдана участнику":
            raise HTTPException(409, "Роль уже назначена") from exc
        raise
    except asyncpg.UniqueViolationError as exc:
        if exc.constraint_name == "role_assignments_pair":
            raise HTTPException(409, "Роль уже назначена") from exc
        raise

    return await queries.read_assignment_for_member_role(conn, body.member_id, body.role_id)


async def revoke(conn, actor, assignment_id, basis):
    # Процедура отзывает по паре, поэтому удерживаем строку исходного ID до отзыва.
    row = await queries.lock_assignment(conn, assignment_id)
    if row is None:
        raise HTTPException(404, MESSAGES[404])
    try:
        await queries.revoke(conn, actor, row["member_id"], row["role_id"], basis)
    except asyncpg.RaiseError as exc:
        if exc.message == f"Сотрудник {actor} не имеет полномочий для управления проектом {row['project_id']}":
            raise HTTPException(403, MESSAGES[403]) from exc
        raise


async def list_project_assignments(conn, actor, project_id, employee_id, active, limit, offset, sort):
    await require_project_scope(conn, actor, project_id)
    return await queries.list_assignments(conn, project_id, employee_id, active, limit, offset, sort)
