import os
from contextlib import asynccontextmanager
from uuid import uuid4

import asyncpg
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from starlette.exceptions import HTTPException

from . import accounts, errors
from .auth import load_jwt_key


@asynccontextmanager
async def lifespan(app: FastAPI):
    if not os.environ.get("DATABASE_URL"):
        raise RuntimeError("Не задана переменная DATABASE_URL")
    app.state.jwt_key = load_jwt_key()
    async with asyncpg.create_pool(os.environ["DATABASE_URL"], min_size=0, max_size=10, timeout=3) as pool:
        app.state.pool = pool
        yield


app = FastAPI(title="Управление доступом к ресурсам проектов", version="0.2.0", lifespan=lifespan)


@app.middleware("http")
async def request_identity(request: Request, call_next):
    request.state.request_id = str(uuid4())
    return await call_next(request)


app.add_exception_handler(HTTPException, errors.http_error)
app.add_exception_handler(RequestValidationError, errors.validation_error)
app.add_exception_handler(asyncpg.PostgresError, errors.sql_error)
app.add_exception_handler(OSError, errors.database_unavailable)
app.add_exception_handler(Exception, errors.unexpected_error)

app.include_router(accounts.router)
