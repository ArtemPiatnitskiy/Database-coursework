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


# Параметры периода применяются до вычисления среднего по проекту.
ROLE_REPORTS = {
    "history": ('''
        SELECT a.audit_id, a.changed_at, a.action, a.employee_id, e.full_name,
               a.actor_employee_id, actor.full_name AS actor_full_name,
               a.role_id, r.name AS role_name, a.basis_request_id, a.basis
        FROM role_assignment_audit a JOIN project_roles r USING(role_id)
        LEFT JOIN employees e ON e.employee_id=a.employee_id
        LEFT JOIN employees actor ON actor.employee_id=a.actor_employee_id
        WHERE r.project_id=$1 AND ($5::text IS NULL OR a.action=$5)
    ''', 'a.changed_at DESC, a.audit_id DESC'),
    "current": ('''
        SELECT a.assignment_id, a.employee_id, a.role_id, a.full_name, a.project_id,
               a.project_name, a.role_name, a.assigned_at, a.source_description, a.source_request_id
        FROM v_current_role_assignments a
        WHERE a.project_id=$1
    ''', 'a.assigned_at DESC, a.assignment_id DESC'),
    "pending": ('''
        SELECT a.* FROM v_pending_role_requests a WHERE a.project_id=$1
    ''', 'a.submitted_at, a.request_id'),
    "monthly": ('''
        SELECT month_start, submitted_count, approved_count, rejected_count, cancelled_count,
               pending_end_of_month, extract(epoch FROM average_review_interval) AS average_seconds
        FROM mv_monthly_role_request_stats a WHERE a.project_id=$1
    ''', 'month_start DESC'),
    "slow": ('''
        SELECT * FROM (
            SELECT rr.request_id, rr.decided_by_name, rr.decided_at, rr.status,
                   pm.employee_id, e.full_name, r.name AS role_name,
                   extract(epoch FROM rr.decided_at-rr.submitted_at) AS review_seconds,
                   extract(epoch FROM avg(rr.decided_at-rr.submitted_at)
                       OVER (PARTITION BY pm.project_id)) AS average_seconds
            FROM role_requests rr JOIN project_members pm USING(member_id)
            JOIN employees e USING(employee_id) JOIN project_roles r ON r.role_id=rr.role_id
            WHERE pm.project_id=$1 AND rr.status IN ('approved', 'rejected')
              AND ($2::timestamptz IS NULL OR rr.decided_at >= $2)
              AND ($3::timestamptz IS NULL OR rr.decided_at < $3)
        ) reviewed WHERE review_seconds > average_seconds
    ''', 'review_seconds DESC, request_id'),
}

ADMIN_MONTHLY = '''
    SELECT date_trunc('month', changed_at AT TIME ZONE 'Europe/Moscow')::date AS month_start,
           admin_role_code, count(*) FILTER (WHERE action='grant') AS grants,
           count(*) FILTER (WHERE action='revoke') AS revokes
    FROM admin_assignment_audit
    WHERE ($1::bigint IS NULL OR project_id=$1)
      AND ($2::timestamptz IS NULL OR changed_at >= $2)
      AND ($3::timestamptz IS NULL OR changed_at < $3)
    GROUP BY 1, 2
'''
