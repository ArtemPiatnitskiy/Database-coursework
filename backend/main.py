import os
from contextlib import asynccontextmanager
from uuid import uuid4

import asyncpg
import jwt
import uvicorn
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException

from app.administration.routes import router as administration_router
from app.audit.routes import router as audit_router
from app.catalog.routes import router as catalog_router
from app.core import errors
from app.core.auth import CLIENT_ID, JWKS_URL
from app.document_access.routes import router as document_access_router
from app.reports.routes import router as reports_router
from app.role_workflow.assignments import router as role_assignments_router
from app.role_workflow.requests import router as role_requests_router


@asynccontextmanager
async def lifespan(app: FastAPI):
    if not os.environ.get("DATABASE_URL"):
        raise RuntimeError("Не задана переменная DATABASE_URL")
    app.state.jwks = jwt.PyJWKClient(JWKS_URL, timeout=3)
    async with asyncpg.create_pool(os.environ["DATABASE_URL"], min_size=0, max_size=10, timeout=3) as pool:
        app.state.pool = pool
        yield


app = FastAPI(
    swagger_ui_init_oauth={
        "clientId": CLIENT_ID,
        "usePkceWithAuthorizationCodeGrant": True,
        "scopes": "openid",
    },
    title="Управление доступом к ресурсам проектов", version="0.2.0", lifespan=lifespan,
)


@app.middleware("http")
async def request_identity(request: Request, call_next):
    request.state.request_id = str(uuid4())
    return await call_next(request)


app.add_exception_handler(HTTPException, errors.http_error)
app.add_exception_handler(RequestValidationError, errors.validation_error)
app.add_exception_handler(asyncpg.PostgresError, errors.sql_error)
app.add_exception_handler(OSError, errors.database_unavailable)
app.add_exception_handler(Exception, errors.unexpected_error)

app.include_router(administration_router)
app.include_router(role_requests_router)
app.include_router(role_assignments_router)
app.include_router(catalog_router)
app.include_router(document_access_router)
app.include_router(audit_router)
app.include_router(reports_router)


if __name__ == "__main__":
    if os.getenv("WEB_ROOT"):
        app.mount("/", StaticFiles(directory=os.environ["WEB_ROOT"], html=True))
    uvicorn.run(
        app,
        host=os.getenv("APP_HOST", "127.0.0.1"),
        port=int(os.getenv("APP_PORT", "8000")),
        access_log=False,
    )
