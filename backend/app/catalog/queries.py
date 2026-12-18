from ..db import fetch_page


DOCUMENT_ORDER = {"document_id": "document_id", "name": "name, document_id"}


OPERATION_ORDER = {"operation_id": "operation_id", "name": "name, operation_id"}


ROLE_ORDER = {"role_id": "role_id", "name": "name, role_id"}


async def insert_document(conn, project_id, name):
    return await conn.fetchrow(
        "INSERT INTO documents (project_id, name) VALUES ($1, $2) RETURNING document_id, project_id, name",
        project_id, name,
    )


async def document_project(conn, document_id):
    return await conn.fetchval("SELECT project_id FROM documents WHERE document_id = $1", document_id)


async def update_document_name(conn, document_id, name):
    return await conn.fetchrow(
        "UPDATE documents SET name = $2 WHERE document_id = $1 RETURNING document_id, project_id, name",
        document_id, name,
    )


async def insert_permission(conn, project_id, document_id, operation_id):
    return await conn.fetchrow(
        """
        INSERT INTO permissions (document_id, operation_id)
        SELECT d.document_id, o.operation_id
        FROM documents d
        JOIN operations o ON o.operation_id = $3 AND o.name IN ('read', 'edit')
        WHERE d.project_id = $1 AND d.document_id = $2
        RETURNING permission_id, $1::bigint AS project_id, document_id, operation_id
        """,
        project_id, document_id, operation_id,
    )


async def permissions_by_id(conn, project_id, permission_ids):
    return await conn.fetch(
        """
        SELECT permission_id, document_id, operation_name
        FROM v_project_permissions
        WHERE project_id = $1 AND permission_id = ANY($2::bigint[])
        """,
        project_id, sorted(permission_ids),
    )


async def change_role_permission(conn, actor, role_id, permission, action, basis):
    await conn.execute(
        "CALL change_role_permission($1, $2, $3, $4, $5, $6)",
        actor, role_id, permission["document_id"], permission["operation_name"], action, basis,
    )


async def insert_role(conn, project_id, name):
    return await conn.fetchval(
        "INSERT INTO project_roles (project_id, name) VALUES ($1, $2) RETURNING role_id", project_id, name,
    )


async def lock_role(conn, role_id):
    return await conn.fetchrow("SELECT project_id, name FROM project_roles WHERE role_id = $1 FOR UPDATE", role_id)


async def role_permission_ids(conn, role_id):
    rows = await conn.fetch("SELECT permission_id FROM role_permissions WHERE role_id = $1", role_id)
    return {row["permission_id"] for row in rows}


async def update_role_name(conn, role_id, name):
    await conn.execute("UPDATE project_roles SET name = $2 WHERE role_id = $1", role_id, name)


DELETE_QUERIES = {
    "document": (
        "SELECT project_id FROM documents WHERE document_id = $1 FOR UPDATE",
        "DELETE FROM documents WHERE document_id = $1",
    ),
    "permission": (
        """
        SELECT d.project_id FROM permissions p JOIN documents d USING (document_id)
        WHERE p.permission_id = $1 FOR UPDATE OF p
        """,
        "DELETE FROM permissions WHERE permission_id = $1",
    ),
    "role": (
        "SELECT project_id FROM project_roles WHERE role_id = $1 FOR UPDATE",
        "DELETE FROM project_roles WHERE role_id = $1",
    ),
}


async def lock_item_project(conn, item_type, item_id):
    return await conn.fetchval(DELETE_QUERIES[item_type][0], item_id)


async def delete_item(conn, item_type, item_id, actor, basis):
    await conn.execute(
        """
        SELECT set_config('app.actor_employee_id', $1, true),
               set_config('app.audit_basis', $2, true),
               set_config('app.role_assignment_basis', $2, true),
               set_config('app.audit_maintenance', 'off', true)
        """,
        str(actor), basis,
    )
    await conn.execute(DELETE_QUERIES[item_type][1], item_id)


async def list_documents(conn, project_id, limit, offset, sort):
    query = "SELECT document_id, project_id, name FROM documents WHERE project_id = $1"
    return await fetch_page(conn, query, (project_id,), DOCUMENT_ORDER[sort], limit, offset)


async def list_operations(conn, limit, offset, sort):
    query = "SELECT operation_id, name FROM operations WHERE name IN ('read', 'edit')"
    return await fetch_page(conn, query, (), OPERATION_ORDER[sort], limit, offset)


async def list_permissions(conn, project_id, document_id, role_id, limit, offset, sort):
    query = """
        SELECT permission_id, project_id, document_id, document_name, operation_id, operation_name
        FROM v_project_permissions v
        WHERE v.project_id = $1 AND ($2::bigint IS NULL OR v.document_id = $2)
          AND ($3::bigint IS NULL OR EXISTS (
              SELECT 1 FROM role_permissions rp JOIN project_roles pr USING (role_id)
              WHERE rp.permission_id = v.permission_id AND rp.role_id = $3 AND pr.project_id = $1
          ))
    """
    return await fetch_page(conn, query, (project_id, document_id, role_id), sort, limit, offset)


async def list_roles(conn, project_id, limit, offset, sort):
    page = await fetch_page(
        conn, "SELECT role_id, project_id, name FROM project_roles WHERE project_id = $1",
        (project_id,), ROLE_ORDER[sort], limit, offset,
    )
    roles = {row["role_id"]: row for row in page["items"]}
    for role in roles.values():
        role.update(permission_ids=[], permissions=[])
    if roles:
        rows = await conn.fetch(
            """
            SELECT rp.role_id, v.permission_id, v.project_id, v.document_id, v.document_name,
                   v.operation_id, v.operation_name
            FROM role_permissions rp JOIN v_project_permissions v USING (permission_id)
            WHERE rp.role_id = ANY($1::bigint[]) AND v.project_id = $2
            ORDER BY rp.permission_id
            """, list(roles), project_id,
        )
        for row in rows:
            permission = dict(row)
            role = roles[permission.pop("role_id")]
            role["permission_ids"].append(permission["permission_id"])
            role["permissions"].append(permission)
    return page
