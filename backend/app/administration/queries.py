import asyncpg

from .schemas import AdminAssignment, Employee, Member, Project
from ..db import fetch_page

EMPLOYEE = "SELECT employee_id, full_name FROM employees"
PROJECT = "SELECT project_id, name FROM projects"
ADMIN = """
    SELECT a.admin_assignment_id, a.employee_id, r.code AS admin_role, a.project_id, a.assigned_at
    FROM admin_assignments a JOIN admin_roles r USING (admin_role_id)
"""
EMPLOYEE_ORDER = {"employee_id": "employee_id", "full_name": "full_name, employee_id"}
PROJECT_ORDER = {"project_id": "project_id", "name": "name, project_id"}
ADMIN_ORDER = {"-assigned_at": "assigned_at DESC, admin_assignment_id",
               "assigned_at": "assigned_at ASC, admin_assignment_id"}


class AccountQueries:
    def __init__(self, conn: asyncpg.Connection):
        self.conn = conn

    async def employee_exists(self, employee_id):
        return await self.conn.fetchval("SELECT EXISTS (SELECT 1 FROM employees WHERE employee_id = $1)", employee_id)

    async def create_employee(self, actor, name):
        employee_id = await self.conn.fetchval("SELECT create_employee($1, $2)", actor, name)
        return await self.employee(employee_id)

    async def rename_employee(self, actor, employee_id, name):
        await self.conn.execute("SELECT rename_employee($1, $2, $3)", actor, employee_id, name)
        return await self.employee(employee_id)

    async def employee(self, employee_id):
        row = await self.conn.fetchrow(EMPLOYEE + " WHERE employee_id = $1", employee_id)
        return Employee.model_validate(dict(row))

    async def create_project(self, actor, name):
        project_id = await self.conn.fetchval("SELECT create_project($1, $2)", actor, name)
        return await self.project(project_id)

    async def rename_project(self, actor, project_id, name):
        await self.conn.execute("SELECT rename_project($1, $2, $3)", actor, project_id, name)
        return await self.project(project_id)

    async def project(self, project_id):
        row = await self.conn.fetchrow(PROJECT + " WHERE project_id = $1", project_id)
        return Project.model_validate(dict(row))

    async def add_member(self, actor, project_id, employee_id):
        member_id = await self.conn.fetchval("SELECT add_project_member($1, $2, $3)", actor, employee_id, project_id)
        row = await self.conn.fetchrow(
            "SELECT member_id, project_id, employee_id FROM project_members WHERE member_id = $1", member_id,
        )
        return Member.model_validate(dict(row))

    async def grant_admin(self, actor, employee_id, role, project_id):
        assignment_id = await self.conn.fetchval(
            "SELECT grant_admin_role($1, $2, $3, $4)", actor, employee_id, role, project_id,
        )
        return await self.admin_by_id(assignment_id)

    async def admin_by_id(self, assignment_id):
        row = await self.conn.fetchrow(ADMIN + " WHERE a.admin_assignment_id = $1", assignment_id)
        return AdminAssignment.model_validate(dict(row))

    async def revoke_admin(self, actor, assignment_id):
        await self.conn.execute("SELECT revoke_admin_role($1, $2)", actor, assignment_id)

    async def delete_employee(self, actor, employee_id):
        await self.conn.execute("SELECT delete_employee($1, $2)", actor, employee_id)

    async def delete_project(self, actor, project_id):
        await self.conn.execute("SELECT delete_project($1, $2)", actor, project_id)

    async def remove_member(self, actor, project_id, member_id):
        await self.conn.execute("SELECT remove_project_member($1, $2, $3)", actor, project_id, member_id)

    async def admin_scope(self, actor, project_id=None, *, any_project=False):
        scope = await self.conn.fetchrow(
            """
            SELECT coalesce(bool_or(a.project_id IS NULL AND r.code IN ('system_admin', 'superadmin')), false)
                       AS global_admin,
                   coalesce(bool_or(r.code = 'project_admin' AND a.project_id IS NOT NULL
                                    AND ($1::boolean OR a.project_id = $2::bigint)), false) AS project_admin
            FROM admin_assignments a JOIN admin_roles r USING (admin_role_id)
            WHERE a.employee_id = $3
            """,
            any_project, project_id, actor,
        )
        return scope["global_admin"], scope["project_admin"]

    async def list_employees(self, actor, limit, offset, sort):
        return await fetch_page(self.conn, EMPLOYEE, (), EMPLOYEE_ORDER[sort], limit, offset)

    async def list_projects(self, actor, limit, offset, sort, *, global_admin):
        if global_admin:
            return await fetch_page(self.conn, PROJECT, (), PROJECT_ORDER[sort], limit, offset)
        query = PROJECT + """
            WHERE EXISTS (
                SELECT 1 FROM admin_assignments a JOIN admin_roles r USING (admin_role_id)
                WHERE a.project_id = projects.project_id
                  AND a.employee_id = $1 AND r.code = 'project_admin'
            )
        """
        return await fetch_page(self.conn, query, (actor,), PROJECT_ORDER[sort], limit, offset)

    async def list_admin(self, actor, project_id, employee_id, active, limit, offset, sort):
        query = """
            SELECT admin_assignment_id, employee_id, admin_role, project_id, assigned_at, full_name, project_name
            FROM v_admin_assignments_display
            WHERE ($1::bigint IS NULL OR project_id = $1)
              AND ($2::bigint IS NULL OR employee_id = $2)
              AND $3::boolean
        """
        return await fetch_page(
            self.conn, query, (project_id, employee_id, active is not False), ADMIN_ORDER[sort], limit, offset,
        )

    async def project_exists(self, project_id):
        return bool(await self.conn.fetchval("SELECT 1 FROM projects WHERE project_id = $1", project_id))

    async def list_members(self, actor, project_id, employee_id, limit, offset):
        query = """
            SELECT member_id, project_id, employee_id, full_name
            FROM v_project_members_display
            WHERE project_id = $1 AND ($2::bigint IS NULL OR employee_id = $2)
        """
        return await fetch_page(self.conn, query, (project_id, employee_id), "member_id", limit, offset)
