from ..db import fetch_page


PERMISSION_ORDER = {"document_id": "document_id, operation", "-document_id": "document_id DESC, operation"}


async def read_content(conn, actor, document_id):
    return await conn.fetchrow(
        """
        SELECT document_id, content FROM documents
        WHERE document_id = $2 AND employee_has_document_access($1, $2, 'read')
        """,
        actor, document_id,
    )


async def replace_content(conn, actor, document_id, content):
    return await conn.fetchrow(
        """
        UPDATE documents SET content = $3
        WHERE document_id = $2 AND employee_has_document_access($1, $2, 'edit')
        RETURNING document_id, content
        """,
        actor, document_id, content,
    )


async def list_permissions(conn, actor, project_id, limit, offset, sort):
    # Проверяем глобальные полномочия один раз в той же транзакции, что и список.
    superadmin = await conn.fetchval(
        """
        SELECT EXISTS (
            SELECT FROM v_admin_assignments_display
            WHERE employee_id = $1 AND project_id IS NULL AND admin_role = 'superadmin'
        )
        """, actor,
    )
    query = """
        SELECT v.project_id, v.project_name, v.document_id, v.document_name,
               v.operation_name AS operation
        FROM v_project_permissions v
    """
    params = [project_id]
    if not superadmin:
        # Несколько ролей могут давать одно и то же разрешение.
        query += """
            JOIN (
                SELECT DISTINCT m.project_id, rp.permission_id
                FROM project_members m
                JOIN role_assignments a USING (member_id)
                JOIN project_roles r ON r.role_id = a.role_id AND r.project_id = m.project_id
                JOIN role_permissions rp ON rp.role_id = r.role_id
                WHERE m.employee_id = $2
            ) allowed USING (project_id, permission_id)
        """
        params.append(actor)
    query += """
        WHERE ($1::bigint IS NULL OR v.project_id = $1)
          AND v.operation_name IN ('read', 'edit')
    """
    return await fetch_page(conn, query, params, PERMISSION_ORDER[sort], limit, offset)
