async def admin_history(conn, actor, limit, offset, start, end):
    rows = await conn.fetch(
        "SELECT * FROM get_admin_assignment_history($1, $2, $3, $4, $5) ORDER BY audit_id",
        actor, limit, offset, start, end,
    )
    return {"items": [dict(row) for row in rows], "limit": limit, "offset": offset}
