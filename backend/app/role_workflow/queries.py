from ..db import fetch_page
from .schemas import RoleAssignment, RoleRequest


REQUEST_ORDER = {
    "-submitted_at": "submitted_at DESC, request_id",
    "submitted_at": "submitted_at ASC, request_id",
}


ASSIGNMENT_ORDER = {
    "-assigned_at": "assigned_at DESC, assignment_id",
    "assigned_at": "assigned_at ASC, assignment_id",
}


REQUEST_SELECT = """
    SELECT rr.request_id, pm.project_id, rr.member_id, rr.role_id, rr.status,
           rr.submitted_at, rr.updated_at, rr.cancelled_at, rr.reason, rr.decided_at, rr.decided_by_employee_id,
           rr.decided_by_name, rr.comment, pm.employee_id, e.full_name, pr.name AS role_name, p.name AS project_name
    FROM role_requests rr JOIN project_members pm USING (member_id)
    JOIN employees e ON e.employee_id = pm.employee_id
    JOIN project_roles pr ON pr.role_id = rr.role_id AND pr.project_id = pm.project_id
    JOIN projects p ON p.project_id = pm.project_id
"""


ASSIGNMENT_SELECT = """
    SELECT assignment_id, pm.project_id, ra.member_id, ra.role_id, ra.assigned_at, ra.source_request_id,
           pm.employee_id, e.full_name, pr.name AS role_name, p.name AS project_name
    FROM role_assignments ra JOIN project_members pm USING (member_id)
    JOIN employees e ON e.employee_id = pm.employee_id
    JOIN project_roles pr ON pr.role_id = ra.role_id AND pr.project_id = pm.project_id
    JOIN projects p ON p.project_id = pm.project_id
"""


async def read_request(conn, request_id):
    row = await conn.fetchrow(REQUEST_SELECT + " WHERE rr.request_id = $1", request_id)
    return RoleRequest.model_validate(dict(row))


async def list_requests(conn, project_id, employee_id, status, limit, offset, sort):
    query = REQUEST_SELECT + """
        WHERE ($1::bigint IS NULL OR pm.project_id = $1)
          AND ($2::bigint IS NULL OR pm.employee_id = $2)
          AND ($3::text IS NULL OR rr.status = $3)
    """
    return await fetch_page(conn, query, (project_id, employee_id, status), REQUEST_ORDER[sort], limit, offset)


async def can_manage_assignments(conn, actor, project_id):
    return await conn.fetchval("SELECT can_manage_role_assignments($1, $2)", actor, project_id)


async def project_exists(conn, project_id):
    return await conn.fetchval("SELECT EXISTS (SELECT 1 FROM projects WHERE project_id = $1)", project_id)


async def submit(conn, actor, body):
    return await conn.fetchval(
        "SELECT submit_role_request($1, $2, $3, $4)", actor, body.project_id, body.role_id, body.reason,
    )


async def edit_request(conn, actor, request_id, reason):
    await conn.execute("CALL edit_role_request($1, $2, $3)", request_id, actor, reason)
    return await read_request(conn, request_id)


async def cancel_request(conn, actor, request_id):
    await conn.execute("CALL cancel_role_request($1, $2)", request_id, actor)
    return await read_request(conn, request_id)


async def decide(conn, actor, request_id, approve, comment):
    command = "CALL approve_role_request($1, $2, $3)" if approve else "CALL reject_role_request($1, $2, $3)"
    await conn.execute(command, request_id, actor, comment)


async def read_assignment_for_request(conn, request_id):
    row = await conn.fetchrow(ASSIGNMENT_SELECT + " WHERE source_request_id = $1", request_id)
    return RoleAssignment.model_validate(dict(row))


async def member_project(conn, member_id):
    return await conn.fetchval("SELECT project_id FROM project_members WHERE member_id = $1", member_id)


async def grant(conn, actor, body):
    await conn.execute(
        "CALL grant_project_role($1, $2, $3, $4)", body.member_id, body.role_id, actor, body.basis.strip(),
    )


async def read_assignment_for_member_role(conn, member_id, role_id):
    row = await conn.fetchrow(ASSIGNMENT_SELECT + " WHERE ra.member_id = $1 AND ra.role_id = $2", member_id, role_id)
    return RoleAssignment.model_validate(dict(row))


async def lock_assignment(conn, assignment_id):
    return await conn.fetchrow(ASSIGNMENT_SELECT + " WHERE assignment_id = $1 FOR UPDATE OF ra", assignment_id)


async def revoke(conn, actor, member_id, role_id, basis):
    await conn.execute("CALL revoke_project_role($1, $2, $3, $4)", member_id, role_id, actor, basis.strip())


async def list_assignments(conn, project_id, employee_id, active, limit, offset, sort):
    query = ASSIGNMENT_SELECT + """
        WHERE pm.project_id = $1
          AND ($2::bigint IS NULL OR pm.employee_id = $2)
          AND $3::boolean
    """
    return await fetch_page(
        conn, query, (project_id, employee_id, active is not False), ASSIGNMENT_ORDER[sort], limit, offset,
    )
