async def fetch_page(conn, query, params, order, limit, offset):
    total = await conn.fetchval(f"SELECT count(*) FROM ({query}) AS filtered", *params)
    items = []
    if offset < total:
        # Вызывающий код передаёт фиксированный SQL и порядок из разрешённого списка.
        rows = await conn.fetch(
            f"{query} ORDER BY {order} LIMIT ${len(params) + 1} OFFSET ${len(params) + 2}",
            *params, limit, offset,
        )
        items = [dict(row) for row in rows]
    return {"items": items, "total": total, "limit": limit, "offset": offset}
