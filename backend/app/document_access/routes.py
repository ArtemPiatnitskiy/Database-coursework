from typing import Literal

from fastapi import APIRouter

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID, QueryID
from ..db import Pool, run
from . import queries, service
from .schemas import ContentInput, DocumentContent, EffectivePermission


router = APIRouter(tags=["Доступ к документам"], responses=error_responses())


@router.get("/documents/{document_id}/content", operation_id="content_read", response_model=DocumentContent)
async def read_content(pool: Pool, document_id: PathID, actor: Actor):
    return await run(
        pool, lambda conn: service.read_content(conn, actor, document_id), read_only=True,
    )


@router.put("/documents/{document_id}/content", operation_id="content_replace", response_model=DocumentContent)
async def replace_content(pool: Pool, document_id: PathID, body: ContentInput, actor: Actor):
    return await run(
        pool, lambda conn: service.replace_content(conn, actor, document_id, body.content), serializable=True,
    )


@router.get("/me/permissions", operation_id="my_permissions", response_model=Page[EffectivePermission])
async def my_permissions(pool: Pool, actor: Actor, project_id: QueryID = None, limit: Limit = 50, offset: Offset = 0,
                         sort: Literal["document_id", "-document_id"] = "document_id"):
    return await run(
        pool, lambda conn: queries.list_permissions(conn, actor, project_id, limit, offset, sort),
        read_only=True,
    )
