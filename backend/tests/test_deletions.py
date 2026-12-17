from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

import psycopg
import pytest
from psycopg.rows import dict_row


def admin_revokes(conn):
    return conn.execute(
        "SELECT * FROM admin_assignment_audit WHERE action = 'revoke' ORDER BY audit_id",
    ).fetchall()


def seed_role_and_document(conn, project, member):
    role = conn.execute(
        "INSERT INTO project_roles (project_id, name) VALUES (%s, 'Reader') RETURNING role_id", (project,),
    ).fetchone()["role_id"]
    document = conn.execute(
        "INSERT INTO documents (project_id, name, content) VALUES (%s, 'Guide', 'private body') RETURNING document_id",
        (project,),
    ).fetchone()["document_id"]
    permission = conn.execute(
        """
        INSERT INTO permissions (document_id, operation_id)
        SELECT %s, operation_id FROM operations WHERE name = 'read'
        RETURNING permission_id
        """,
        (document,),
    ).fetchone()["permission_id"]
    conn.execute("INSERT INTO role_permissions (role_id, permission_id) VALUES (%s, %s)", (role, permission))
    request = conn.execute(
        """
        INSERT INTO role_requests (member_id, role_id, status, decided_at, decided_by_employee_id, decided_by_name)
        SELECT %s, %s, 'approved', CURRENT_TIMESTAMP, employee_id, full_name
        FROM employees WHERE full_name = 'system'
        RETURNING request_id
        """,
        (member, role),
    ).fetchone()["request_id"]
    assignment = conn.execute(
        """
        INSERT INTO role_assignments (member_id, role_id, source_request_id)
        VALUES (%s, %s, %s) RETURNING assignment_id
        """,
        (member, role, request),
    ).fetchone()["assignment_id"]
    return role, document, permission, request, assignment


def test_delete_global_admin_requires_superadmin_and_records_admin_revoke(api_headers, api):
    client, dsn, people = api
    # A system administrator is forbidden from deleting a superadmin or themselves.
    for target in ("super", "system"):
        response = client.delete(f"/employees/{people[target]}", headers=api_headers("system"))
        assert response.status_code == 403
        assert response.json()["code"] == "forbidden"

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert admin_revokes(conn) == []
        assert conn.execute("SELECT count(*) AS n FROM admin_assignments").fetchone()["n"] == 2

    response = client.delete(f"/employees/{people['super']}", headers=api_headers("super"))
    assert response.status_code == 204 and not response.content
    assert client.delete(f"/employees/{people['super']}", headers=api_headers("system")).status_code == 404

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute(
            "SELECT 1 FROM employees WHERE employee_id = %s", (people["super"],),
        ).fetchone() is None
        [revoke] = admin_revokes(conn)
        assert revoke["actor_employee_id"] == revoke["employee_id"] == people["super"]
        assert revoke["project_id"] is None
        assert revoke["admin_role_code"] == "superadmin"


def test_employee_deletion_removes_memberships_but_keeps_projects(api_headers, api, project_scope):
    client, dsn, people = api
    own, foreign = project_scope
    for project in (own, foreign):
        response = client.post(f"/projects/{project}/members", headers=api_headers("system"),
                               json={"employee_id": people["plain"]})
        assert response.status_code == 201
    assert client.delete(f"/employees/{people['plain']}", headers=api_headers("system")).status_code == 204

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert admin_revokes(conn) == []
        assert conn.execute("SELECT count(*) AS n FROM projects").fetchone()["n"] == 2
        assert conn.execute(
            "SELECT 1 FROM project_members WHERE employee_id = %s", (people["plain"],),
        ).fetchone() is None


def test_delete_project_cascades_and_keeps_other_project(api_headers, api, project_scope):
    client, dsn, people = api
    own, foreign = project_scope
    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        member = conn.execute(
            "SELECT member_id FROM project_members WHERE employee_id = %s", (people["project"],),
        ).fetchone()["member_id"]
        role, document, permission, request, assignment = seed_role_and_document(conn, own, member)
        # A role from the surviving project must remain when its permission is removed.
        surviving_role = conn.execute(
            "INSERT INTO project_roles (project_id, name) VALUES (%s, 'Other role') RETURNING role_id",
            (foreign,),
        ).fetchone()["role_id"]
        conn.execute("INSERT INTO role_permissions VALUES (%s, %s)", (surviving_role, permission))

    path = f"/projects/{own}"
    assert client.delete(path, headers=api_headers("project")).status_code == 403
    response = client.delete(path, headers=api_headers("system"))
    assert response.status_code == 204 and response.content == b""
    assert client.delete(path, headers=api_headers("system")).status_code == 404

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute("SELECT 1 FROM documents WHERE document_id = %s", (document,)).fetchone() is None
        assert conn.execute("SELECT 1 FROM permissions WHERE permission_id = %s", (permission,)).fetchone() is None
        assert conn.execute("SELECT 1 FROM role_requests WHERE request_id = %s", (request,)).fetchone() is None
        assert conn.execute("SELECT 1 FROM role_assignments WHERE assignment_id = %s", (assignment,)).fetchone() is None
        assert conn.execute("SELECT 1 FROM project_roles WHERE role_id = %s", (role,)).fetchone() is None
        assert conn.execute("SELECT role_id FROM project_roles").fetchone()["role_id"] == surviving_role
        assert not conn.execute("SELECT 1 FROM role_permissions").fetchall()
        assert conn.execute("SELECT project_id FROM projects").fetchone()["project_id"] == foreign
        assert conn.execute(
            "SELECT count(*) AS n FROM admin_assignment_audit WHERE action = 'revoke' AND project_id = %s", (own,),
        ).fetchone()["n"] == 1


def test_remove_member_checks_scope_and_does_not_remove_other_memberships(api_headers, api, project_scope):
    client, dsn, people = api
    own, foreign = project_scope
    for project in (own, foreign):
        assert client.post(f"/projects/{project}/members", headers=api_headers("system"),
                           json={"employee_id": people["plain"]}).status_code == 201
    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        ids = {row["project_id"]: row["member_id"] for row in conn.execute(
            "SELECT project_id, member_id FROM project_members WHERE employee_id = %s", (people["plain"],),
        )}
        protected_id = conn.execute(
            "SELECT member_id FROM project_members WHERE employee_id = %s AND project_id = %s",
            (people["project"], own),
        ).fetchone()["member_id"]
        role, _, _, _, assignment = seed_role_and_document(conn, own, ids[own])
    actor = api_headers("project")
    assert client.delete(f"/projects/{own}/members/{protected_id}", headers=actor).status_code == 403
    assert client.delete(f"/projects/{foreign}/members/{ids[foreign]}", headers=actor).status_code == 403
    assert client.delete(f"/projects/{own}/members/{ids[foreign]}", headers=actor).status_code == 404
    path = f"/projects/{own}/members/{ids[own]}"
    assert client.delete(path, headers=actor).status_code == 204
    assert client.delete(path, headers=actor).status_code == 404

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute("SELECT 1 FROM role_assignments WHERE assignment_id = %s", (assignment,)).fetchone() is None
        assert conn.execute(
            "SELECT project_id FROM project_members WHERE employee_id = %s", (people["plain"],),
        ).fetchone()["project_id"] == foreign
        assert conn.execute("SELECT role_id FROM project_roles").fetchone()["role_id"] == role


def test_cascade_audit_failure_rolls_back_root_and_admin_assignment(api_headers, api, project_scope):
    client, dsn, people = api
    own, _ = project_scope
    with psycopg.connect(dsn) as conn:
        conn.execute("ALTER TABLE admin_assignment_audit ADD CONSTRAINT test_reject_revoke CHECK (action <> 'revoke')")
    response = client.delete(f"/projects/{own}", headers=api_headers("system"))
    assert response.status_code == 500
    assert response.json()["code"] == "internal_error"

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute("SELECT 1 FROM projects WHERE project_id = %s", (own,)).fetchone()
        assert conn.execute(
            "SELECT 1 FROM admin_assignments WHERE project_id = %s AND employee_id = %s", (own, people["project"]),
        ).fetchone()
        assert admin_revokes(conn) == []


def test_concurrent_project_deletions_record_one_admin_revoke(api_headers, api, project_scope):
    client, dsn, _ = api
    own, _ = project_scope
    ready = Barrier(2)

    def remove():
        ready.wait(timeout=5)
        return client.delete(f"/projects/{own}", headers=api_headers("system")).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        calls = [pool.submit(remove), pool.submit(remove)]
        assert sorted(call.result(timeout=10) for call in calls) == [204, 404]
    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        [revoke] = admin_revokes(conn)
        assert revoke["project_id"] == own


def test_concurrent_global_grant_cannot_be_bypassed_by_employee_deletion(api_headers, api):
    client, dsn, people = api
    with psycopg.connect(dsn) as first:
        first.execute("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE")
        first.execute("SELECT employee_id FROM employees WHERE employee_id = %s", (people["plain"],)).fetchone()
        grant = client.post("/admin-assignments", headers=api_headers("super"), json={
            "employee_id": people["plain"], "admin_role": "system_admin",
        })
        assert grant.status_code == 201
        with pytest.raises(psycopg.errors.SerializationFailure):
            first.execute("SELECT delete_employee(%s, %s)", (people["system"], people["plain"]))
        first.rollback()
    retry = client.delete(f"/employees/{people['plain']}", headers=api_headers("system"))
    assert retry.status_code == 403
    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert admin_revokes(conn) == []
        assert conn.execute(
            "SELECT 1 FROM admin_assignments WHERE employee_id = %s", (people["plain"],),
        ).fetchone()
