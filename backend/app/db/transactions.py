from collections.abc import Awaitable, Callable
from typing import Annotated, TypeVar

import asyncpg
from fastapi import Depends, Request


T = TypeVar("T")


async def run(
    pool: asyncpg.Pool,
    action: Callable[[asyncpg.Connection], Awaitable[T]],
    *,
    serializable: bool = False,
    read_only: bool = False,
) -> T:
    isolation = "serializable" if serializable else "repeatable_read" if read_only else "read_committed"
    attempts = 3 if serializable else 1
    for attempt in range(attempts):
        try:
            async with pool.acquire(timeout=3) as conn:
                async with conn.transaction(isolation=isolation, readonly=read_only):
                    return await action(conn)
        except asyncpg.SerializationError:
            if attempt == attempts - 1:
                raise


async def get_pool(request: Request) -> asyncpg.Pool:
    return request.app.state.pool


Pool = Annotated[asyncpg.Pool, Depends(get_pool)]
