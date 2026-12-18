from fastapi import HTTPException

from ..core.errors import MESSAGES
from . import queries
from .schemas import DocumentContent


def require_content(row):
    if row is None:
        raise HTTPException(403, MESSAGES[403])
    return DocumentContent.model_validate(dict(row))


async def read_content(conn, actor, document_id):
    return require_content(await queries.read_content(conn, actor, document_id))


async def replace_content(conn, actor, document_id, content):
    return require_content(await queries.replace_content(conn, actor, document_id, content))
