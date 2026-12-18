import logging
from uuid import UUID

import asyncpg
from fastapi import Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from starlette.exceptions import HTTPException

log = logging.getLogger(__name__)

CODES = {
    401: "unauthenticated", 403: "forbidden", 404: "not_found",
    409: "conflict", 422: "invalid_input", 500: "internal_error", 503: "unavailable",
}
MESSAGES = {
    403: "Недостаточно полномочий",
    404: "Объект не найден",
    422: "Некорректные данные запроса",
    500: "Внутренняя ошибка",
    503: "Сервис временно недоступен",
}

CONFLICTS = {
    "projects_members_pair": "Сотрудник уже участвует в проекте",
    "admin_assignments_pair": "Административное назначение уже существует",
    "projects_name_unique": "Название проекта уже занято",
    "permissions_pair": "Разрешение для этой пары уже зарегистрировано",
}
MISSING = {
    "project_members_employees_fk": "Сотрудник не найден",
    "project_members_project_fk": "Проект не найден",
    "admin_assignments_employee_fk": "Получатель назначения не найден",
    "admin_assignments_member_fk": "Сотрудник не участвует в проекте",
    "documents_project_fk": "Проект не найден",
    "permissions_document_fk": "Документ не найден",
    "permissions_operation_fk": "Операция не найдена",
}
INPUT_COLUMNS = {
    ("employees", "full_name"), ("projects", "name"),
    ("project_members", "employee_id"), ("project_members", "project_id"),
}


class Error(BaseModel):
    code: str
    message: str
    request_id: UUID


def error_responses(*additional_statuses: int) -> dict:
    responses = {status: {"model": Error} for status in (401, 403, 422, 500, 503, *additional_statuses)}
    responses[401]["headers"] = {"WWW-Authenticate": {"schema": {"type": "string"}}}
    return responses


def reply(request: Request, status: int, message: str, headers=None) -> JSONResponse:
    return JSONResponse(
        status_code=status,
        content={"code": CODES[status], "message": message, "request_id": request.state.request_id},
        headers=headers,
    )


async def http_error(request: Request, exc: HTTPException) -> JSONResponse:
    # FastAPI wraps a decoding failure while reading the JSON body in HTTP 400.
    if exc.status_code == 400 and isinstance(exc.__cause__, UnicodeDecodeError):
        return reply(request, 422, MESSAGES[422])
    if exc.status_code not in CODES:
        return JSONResponse(status_code=exc.status_code, content={"detail": exc.detail}, headers=exc.headers)
    return reply(request, exc.status_code, str(exc.detail), exc.headers)


async def validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
    return reply(request, 422, MESSAGES[422])


async def unexpected_error(request: Request, exc: Exception) -> JSONResponse:
    log.error("Request %s failed (%s)", request.state.request_id, type(exc).__name__)
    return reply(request, 500, MESSAGES[500])


def classify_sql_error(exc: asyncpg.PostgresError) -> tuple[int, str]:
    state = exc.sqlstate
    constraint = exc.constraint_name

    # PostgreSQL distinguishes explicit RAISE from a database ACL failure.
    if state == "42501" and exc.server_source_function == "exec_stmt_raise":
        return 403, MESSAGES[403]
    if state == "P1001":
        return 409, "Заявка уже рассмотрена или отменена"
    if state == "P0002":
        return 404, MESSAGES[404]
    if state == "23505" and constraint in CONFLICTS:
        return 409, CONFLICTS[constraint]
    if state == "23503" and constraint in MISSING:
        return 404, MISSING[constraint]
    if state == "23514" and (
        exc.table_name == "admin_assignments" and constraint is None
    ):
        return 422, MESSAGES[422]
    if state == "23502" and (exc.table_name, exc.column_name) in INPUT_COLUMNS:
        return 422, MESSAGES[422]
    if state in {"22023", "22001"}:
        return 422, MESSAGES[422]
    if state in {"40001", "57P01", "57P02", "57P03", "53300"}:
        return 503, MESSAGES[503]
    if state and state.startswith("08"):
        return 503, MESSAGES[503]
    return 500, MESSAGES[500]


async def sql_error(request: Request, exc: asyncpg.PostgresError) -> JSONResponse:
    status, message = classify_sql_error(exc)
    if status >= 500:
        log.error("Request %s PostgreSQL error SQLSTATE=%s constraint=%s",
                  request.state.request_id, exc.sqlstate, exc.constraint_name)
    return reply(request, status, message)


async def database_unavailable(request: Request, exc: OSError) -> JSONResponse:
    log.warning("Request %s connection failed (%s)", request.state.request_id, type(exc).__name__)
    return reply(request, 503, MESSAGES[503])
