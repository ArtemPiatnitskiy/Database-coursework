import psycopg
import pytest


@pytest.mark.parametrize("role,status", [
    ("plain", 403), ("project", 403), ("system", 200), ("super", 200),
])
def test_employee_directory_permissions(api_headers, api, project_scope, role, status):
    client, _, people = api
    response = client.get("/employees", headers=api_headers(role))
    assert response.status_code == status, response.text
    if status == 200:
        assert {item["employee_id"] for item in response.json()["items"]} == set(people.values())
    else:
        assert response.json()["code"] == "forbidden"


@pytest.mark.parametrize("path", [
    "/admin-assignments", "/admin-assignments/history", "/reports/project-administration",
])
def test_project_admin_cannot_read_organization_reports(api_headers, api, project_scope, path):
    client, _, _ = api
    denied = client.get(path, headers=api_headers("project"))
    assert denied.status_code == 403
    assert denied.json()["code"] == "forbidden"
    assert client.get(path, headers=api_headers("system")).status_code == 200


def test_project_admin_can_read_only_own_project(api_headers, api, project_scope):
    client, _, people = api
    own, foreign = project_scope
    project_admin = api_headers("project")
    response = client.get("/projects", headers=project_admin)
    assert response.status_code == 200
    assert response.json()["total"] == 1
    assert [project["project_id"] for project in response.json()["items"]] == [own]
    response = client.get(f"/projects/{own}/members", headers=project_admin)
    assert response.status_code == 200
    assert response.json()["items"][0]["employee_id"] == people["project"]
    response = client.get(f"/projects/{foreign}/members", headers=project_admin)
    assert response.status_code == 403
    assert response.json()["code"] == "forbidden"


def test_project_admin_can_add_members_only_in_own_project(api_headers, api, project_scope):
    client, dsn, people = api
    own, foreign = project_scope
    project_admin = api_headers("project")
    target = {"employee_id": people["plain"]}
    denied = client.post(f"/projects/{foreign}/members", headers=project_admin, json=target)
    assert denied.status_code == 403
    assert denied.json()["code"] == "forbidden"
    added = client.post(f"/projects/{own}/members", headers=project_admin, json=target)
    assert added.status_code == 201
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT project_id FROM project_members WHERE employee_id = %s", (people["plain"],),
        ).fetchall() == [(own,)]


@pytest.mark.parametrize("actor", ["plain", "project"])
def test_employee_and_project_admin_cannot_create_project(api_headers, api, project_scope, actor):
    client, dsn, _ = api
    response = client.post("/projects", headers=api_headers(actor), json={"name": "Forbidden project"})
    assert response.status_code == 403
    assert response.json()["code"] == "forbidden"
    with psycopg.connect(dsn) as conn:
        assert not conn.execute("SELECT 1 FROM projects WHERE name = 'Forbidden project'").fetchall()


def test_only_superadmin_can_grant_and_revoke_global_role(api_headers, api):
    client, dsn, people = api
    target = {"employee_id": people["plain"], "admin_role": "system_admin"}
    denied = client.post("/admin-assignments", headers=api_headers("system"), json=target)
    assert denied.status_code == 403
    assert denied.json()["code"] == "forbidden"
    allowed = client.post("/admin-assignments", headers=api_headers("super"), json=target)
    assert allowed.status_code == 201
    path = f"/admin-assignments/{allowed.json()['admin_assignment_id']}"
    denied = client.delete(path, headers=api_headers("system"))
    assert denied.status_code == 403
    assert denied.json()["code"] == "forbidden"
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT action FROM admin_assignment_audit WHERE employee_id = %s", (people["plain"],),
        ).fetchall() == [("grant",)]
    assert client.delete(path, headers=api_headers("super")).status_code == 204
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT action FROM admin_assignment_audit WHERE employee_id = %s ORDER BY audit_id", (people["plain"],),
        ).fetchall() == [("grant",), ("revoke",)]
