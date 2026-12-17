from typing import Annotated

from fastapi import APIRouter, Query

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, PageSlice, Timestamp
from ..core.validation import validate_history_period
from ..db import Pool, run
from . import queries
from .schemas import AdminHistoryItem


router = APIRouter(tags=["Аудит"], responses=error_responses())


@router.get("/admin-assignments/history", operation_id="admin_assignment_history",
            summary="История административных назначений", response_model=PageSlice[AdminHistoryItem])
async def admin_history(
    pool: Pool,
    actor: Actor,
    limit: Limit = 50,
    offset: Annotated[int, Query(ge=0, le=2_147_483_647)] = 0,
    start: Annotated[Timestamp | None, Query(alias="from")] = None,
    end: Annotated[Timestamp | None, Query(alias="to")] = None,
):
    validate_history_period(start, end)
    return await run(pool, lambda conn: queries.admin_history(conn, actor, limit, offset, start, end), read_only=True)
