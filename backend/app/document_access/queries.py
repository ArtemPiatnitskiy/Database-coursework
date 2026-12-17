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
    query = """
        SELECT project_id, document_id, operation_name AS operation
        FROM v_project_permissions
        WHERE ($2::bigint IS NULL OR project_id = $2)
          AND employee_has_document_access($1, document_id, operation_name)
    """
    return await fetch_page(conn, query, (actor, project_id), PERMISSION_ORDER[sort], limit, offset)
