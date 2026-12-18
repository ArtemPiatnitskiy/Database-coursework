from fastapi import HTTPException

from ..administration.service import AccountService
from ..core.errors import MESSAGES
from . import queries
from .schemas import DocumentMetadata, Permission, ProjectRole


async def require_catalog_project(conn, actor, project_id):
    scope = AccountService(conn)
    await scope.require_scope(actor, project_id)
    if not await scope.queries.project_exists(project_id):
        raise HTTPException(404, MESSAGES[404])


async def create_document(conn, actor, project_id, body):
    await require_catalog_project(conn, actor, project_id)
    row = await queries.insert_document(conn, project_id, body.name)
    return DocumentMetadata.model_validate(dict(row))


async def rename_document(conn, actor, document_id, body):
    project_id = await queries.document_project(conn, document_id)
    if project_id is None:
        raise HTTPException(404, MESSAGES[404])
    await AccountService(conn).require_scope(actor, project_id)
    row = await queries.update_document_name(conn, document_id, body.name)
    return DocumentMetadata.model_validate(dict(row))


async def register_permission(conn, actor, project_id, body):
    await require_catalog_project(conn, actor, project_id)
    row = await queries.insert_permission(conn, project_id, body.document_id, body.operation_id)
    if row is None:
        raise HTTPException(404, MESSAGES[404])
    return Permission.model_validate(dict(row))


async def role_permissions_by_id(conn, project_id, permission_ids):
    rows = await queries.permissions_by_id(conn, project_id, permission_ids)
    if len(rows) != len(permission_ids):
        raise HTTPException(404, "Разрешение не найдено в проекте")
    return {row["permission_id"]: row for row in rows}


async def change_role_permissions(conn, actor, role_id, permissions, removed, added, basis):
    for action, permission_ids in (("revoke", removed), ("grant", added)):
        for permission_id in sorted(permission_ids):
            await queries.change_role_permission(conn, actor, role_id, permissions[permission_id], action, basis)


async def create_role(conn, actor, project_id, body):
    await require_catalog_project(conn, actor, project_id)
    desired = set(body.permission_ids)
    permissions = await role_permissions_by_id(conn, project_id, desired)
    role_id = await queries.insert_role(conn, project_id, body.name)
    await change_role_permissions(conn, actor, role_id, permissions, set(), desired, body.basis.strip())
    return ProjectRole(role_id=role_id, project_id=project_id, name=body.name, permission_ids=sorted(desired))


async def replace_role(conn, actor, role_id, body):
    role = await queries.lock_role(conn, role_id)
    if role is None:
        raise HTTPException(404, MESSAGES[404])
    project_id = role["project_id"]
    await AccountService(conn).require_scope(actor, project_id)
    current = await queries.role_permission_ids(conn, role_id)
    desired = set(body.permission_ids)
    if role["name"] != body.name or current != desired:
        permissions = await role_permissions_by_id(conn, project_id, current | desired)
        # При изменении состава тоже обновляем строку роли для конкурирующих PUT.
        await queries.update_role_name(conn, role_id, body.name)
        await change_role_permissions(
            conn, actor, role_id, permissions, current - desired, desired - current, body.basis.strip(),
        )
    return ProjectRole(role_id=role_id, project_id=project_id, name=body.name, permission_ids=sorted(desired))


async def delete_item(conn, actor, item_type, item_id, basis):
    project_id = await queries.lock_item_project(conn, item_type, item_id)
    if project_id is None:
        raise HTTPException(404, MESSAGES[404])
    await AccountService(conn).require_scope(actor, project_id)
    await queries.delete_item(conn, item_type, item_id, actor, basis)


async def list_documents(conn, actor, project_id, limit, offset, sort):
    await require_catalog_project(conn, actor, project_id)
    return await queries.list_documents(conn, project_id, limit, offset, sort)


async def list_operations(conn, actor, project_id, limit, offset, sort):
    await require_catalog_project(conn, actor, project_id)
    return await queries.list_operations(conn, limit, offset, sort)


async def list_permissions(conn, actor, project_id, document_id, role_id, limit, offset, sort):
    await require_catalog_project(conn, actor, project_id)
    return await queries.list_permissions(conn, project_id, document_id, role_id, limit, offset, sort)


async def list_roles(conn, actor, project_id, limit, offset, sort):
    await require_catalog_project(conn, actor, project_id)
    return await queries.list_roles(conn, project_id, limit, offset, sort)
