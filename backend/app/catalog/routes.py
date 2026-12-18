from typing import Literal

from fastapi import APIRouter, Response

from ..core.auth import Actor
from ..core.errors import error_responses
from ..core.schemas import Limit, Offset, Page, PathID, QueryID
from ..db import Pool, run
from . import service
from .schemas import DocumentInput, DocumentMetadata, Operation, Permission, PermissionInput, PermissionListItem, ProjectRole, RoleInput, RoleListItem


router = APIRouter(tags=["Каталог доступа"], responses=error_responses(404))


@router.post("/projects/{project_id}/documents", operation_id="document_create", status_code=201,
             response_model=DocumentMetadata)
async def create_document(pool: Pool, project_id: PathID, body: DocumentInput, actor: Actor):
    return await run(pool, lambda conn: service.create_document(conn, actor, project_id, body), serializable=True)


@router.patch("/documents/{document_id}", operation_id="document_rename", response_model=DocumentMetadata)
async def rename_document(pool: Pool, document_id: PathID, body: DocumentInput, actor: Actor):
    return await run(pool, lambda conn: service.rename_document(conn, actor, document_id, body), serializable=True)


@router.post("/projects/{project_id}/permissions", operation_id="permission_register", status_code=201,
             response_model=Permission, responses=error_responses(404, 409))
async def register_permission(pool: Pool, project_id: PathID, body: PermissionInput, actor: Actor):
    return await run(pool, lambda conn: service.register_permission(conn, actor, project_id, body), serializable=True)


@router.post("/projects/{project_id}/roles", operation_id="role_create", status_code=201,
             response_model=ProjectRole)
async def create_role(pool: Pool, project_id: PathID, body: RoleInput, actor: Actor):
    return await run(pool, lambda conn: service.create_role(conn, actor, project_id, body), serializable=True)


@router.put("/roles/{role_id}", operation_id="role_replace", response_model=ProjectRole)
async def replace_role(pool: Pool, role_id: PathID, body: RoleInput, actor: Actor):
    return await run(pool, lambda conn: service.replace_role(conn, actor, role_id, body), serializable=True)


@router.delete("/documents/{document_id}", operation_id="document_delete", status_code=204)
async def delete_document(pool: Pool, document_id: PathID, actor: Actor):
    await run(
        pool, lambda conn: service.delete_item(conn, actor, "document", document_id, f"Удаление документа №{document_id}"),
        serializable=True,
    )
    return Response(status_code=204)


@router.delete("/permissions/{permission_id}", operation_id="permission_delete", status_code=204)
async def delete_permission(pool: Pool, permission_id: PathID, actor: Actor):
    await run(
        pool, lambda conn: service.delete_item(conn, actor, "permission", permission_id, f"Удаление разрешения №{permission_id}"),
        serializable=True,
    )
    return Response(status_code=204)


@router.delete("/roles/{role_id}", operation_id="role_delete", status_code=204)
async def delete_role(pool: Pool, role_id: PathID, actor: Actor):
    await run(
        pool, lambda conn: service.delete_item(conn, actor, "role", role_id, f"Удаление роли №{role_id}"),
        serializable=True,
    )
    return Response(status_code=204)


@router.get("/projects/{project_id}/documents", operation_id="document_list", response_model=Page[DocumentMetadata])
async def list_documents(pool: Pool, project_id: PathID, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                         sort: Literal["document_id", "name"] = "document_id"):
    return await run(
        pool, lambda conn: service.list_documents(conn, actor, project_id, limit, offset, sort),
        read_only=True,
    )


@router.get("/projects/{project_id}/operations", operation_id="operation_list", response_model=Page[Operation])
async def list_operations(pool: Pool, project_id: PathID, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                          sort: Literal["operation_id", "name"] = "operation_id"):
    return await run(
        pool, lambda conn: service.list_operations(conn, actor, project_id, limit, offset, sort),
        read_only=True,
    )


@router.get("/projects/{project_id}/permissions", operation_id="permission_list", response_model=Page[PermissionListItem])
async def list_permissions(pool: Pool, project_id: PathID, actor: Actor, document_id: QueryID = None,
                           role_id: QueryID = None,
                           limit: Limit = 50, offset: Offset = 0, sort: Literal["permission_id"] = "permission_id"):
    return await run(
        pool, lambda conn: service.list_permissions(conn, actor, project_id, document_id, role_id, limit, offset, sort),
        read_only=True,
    )


@router.get("/projects/{project_id}/roles", operation_id="role_list", response_model=Page[RoleListItem])
async def list_roles(pool: Pool, project_id: PathID, actor: Actor, limit: Limit = 50, offset: Offset = 0,
                     sort: Literal["role_id", "name"] = "role_id"):
    return await run(
        pool, lambda conn: service.list_roles(conn, actor, project_id, limit, offset, sort),
        read_only=True,
    )
