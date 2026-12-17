from ..db import fetch_page


ROLE_USAGE_ORDER = {"role_id": "role_id", "-accessible_documents": "accessible_documents DESC, role_id"}


async def project_administration_report(conn, actor, limit, offset):
    total = await conn.fetchval("SELECT count(*) FROM projects")
    rows = []
    if offset < total:
        rows = await conn.fetch(
            "SELECT * FROM get_project_administration_report($1) ORDER BY project_id LIMIT $2 OFFSET $3",
            actor, limit, offset,
        )
    return {"items": [dict(row) for row in rows], "total": total, "limit": limit, "offset": offset}


async def role_usage(conn, project_id, limit, offset, sort):
    query = "SELECT * FROM v_project_role_overview WHERE project_id = $1"
    return await fetch_page(conn, query, (project_id,), ROLE_USAGE_ORDER[sort], limit, offset)
