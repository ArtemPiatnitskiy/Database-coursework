from uuid import UUID

import psycopg
import pytest


def assert_error(response, status, code):
    assert response.status_code == status, response.text
    assert response.headers["content-type"] == "application/json"
    payload = response.json()
    assert set(payload) == {"code", "message", "request_id"}
    assert payload["code"] == code
    assert payload["message"]
    assert UUID(payload["request_id"]).version == 4


@pytest.mark.parametrize("headers", [{}, {"Authorization": "Bearer wrong"}], ids=["missing", "unknown"])
def test_authentication_error(validation_client, headers):
    response = validation_client.get("/projects", headers=headers)
    assert_error(response, 401, "unauthenticated")
    assert response.headers["WWW-Authenticate"] == "Bearer"


@pytest.mark.parametrize("raw", [b'{"name":"\xff"}', b'{"name":"x"'], ids=["malformed-utf8", "malformed-json"])
def test_json_decoding_error(validation_client, validation_headers, raw):
    response = validation_client.post("/projects", content=raw, headers={**validation_headers, "Content-Type": "application/json"})
    assert_error(response, 422, "invalid_input")


@pytest.mark.parametrize("method,path,field", [
    ("POST", "/projects", "name"),
    ("PATCH", "/projects/1", "name"),
    ("POST", "/employees", "full_name"),
    ("PATCH", "/employees/1", "full_name"),
])
@pytest.mark.parametrize("value", ["", "  ", "\t\n", "\u00a0\u2003\u202f"], ids=[
    "empty", "spaces", "tabs-newlines", "unicode-spaces",
])
def test_blank_name_at_api(validation_client, validation_headers, method, path, field, value):
    response = validation_client.request(
        method, path, headers=validation_headers, json={field: value},
    )
    assert_error(response, 422, "invalid_input")


@pytest.mark.parametrize("method,path,body", [
    ("POST", "/employees", {"full_name": "Name", "actor_employee_id": 1}),
    ("POST", "/projects", {"name": "x" * 257}),
    ("POST", "/projects/1/members", {"employee_id": "1"}),
    ("PATCH", "/employees/9007199254740992", {"full_name": "Name"}),
    ("GET", "/projects?offset=-1", None),
    ("GET", "/projects?limit=101", None),
    ("GET", "/projects?sort=bad", None),
], ids=["extra-field", "long-name", "string-id", "large-id", "offset", "limit", "sort"])
def test_request_validation_error(validation_client, validation_headers, method, path, body):
    response = validation_client.request(
        method, path, headers=validation_headers, json=body,
    )
    assert_error(response, 422, "invalid_input")


@pytest.mark.parametrize("table,column", [("employees", "full_name"), ("projects", "name")])
def test_database_accepts_blank_names_but_api_validates_them(prepared_db, table, column):
    from psycopg import sql

    dsn, _ = prepared_db
    insert = sql.SQL("INSERT INTO {} ({}) VALUES (%s)").format(
        sql.Identifier(table), sql.Identifier(column),
    )
    with psycopg.connect(dsn, autocommit=True) as conn:
        conn.execute(insert, (" \t\n\u00a0\u2003",))


def test_names_with_text_keep_surrounding_spaces(api_headers, api):
    client, dsn, _ = api
    system = api_headers("system")
    response = client.post("/projects", headers=system, json={"name": "  Доступ\t"})
    assert response.status_code == 201, response.text
    project = response.json()
    assert project["name"] == "  Доступ\t"
    response = client.patch(f"/projects/{project['project_id']}", headers=system, json={"name": "\u00a0\t"})
    assert_error(response, 422, "invalid_input")
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT name FROM projects WHERE project_id = %s", (project["project_id"],),
        ).fetchone()[0] == project["name"]


@pytest.mark.parametrize("method,path,body,status,code", [
    ("PATCH", "/employees/9999", {"full_name": "Name"}, 404, "not_found"),
    ("POST", "/projects/9999/members", {"employee_id": 1}, 404, "not_found"),
    ("DELETE", "/admin-assignments/9999", None, 404, "not_found"),
    ("POST", "/admin-assignments", {"employee_id": 9999, "admin_role": "system_admin"}, 404, "not_found"),
    ("POST", "/admin-assignments", {"employee_id": 4, "admin_role": "project_admin"}, 422, "invalid_input"),
], ids=["employee", "project", "assignment", "target-employee", "missing-admin-project"])
def test_database_errors_use_api_contract(api_headers, api, method, path, body, status, code):
    client, _, _ = api
    response = client.request(method, path, headers=api_headers("super"), json=body)
    assert_error(response, status, code)


def test_duplicate_project_does_not_change_existing_record(api_headers, api, project_scope):
    client, dsn, _ = api
    first, second = project_scope
    system = api_headers("system")
    name = "Managed by project admin"
    create = client.post("/projects", headers=system, json={"name": name})
    assert_error(create, 409, "conflict")
    rename = client.patch(f"/projects/{second}", headers=system, json={"name": name})
    assert_error(rename, 409, "conflict")
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT project_id, name FROM projects ORDER BY project_id").fetchall() == [
            (first, name), (second, "Other project"),
        ]


def test_admin_grant_requires_membership_and_does_not_repeat_audit(api_headers, api, project_scope):
    client, dsn, people = api
    own, _ = project_scope
    payload = {"admin_role": "project_admin", "project_id": own}
    system = api_headers("system")
    no_member = client.post("/admin-assignments", headers=system, json={
        **payload, "employee_id": people["plain"],
    })
    assert_error(no_member, 404, "not_found")
    duplicate = client.post("/admin-assignments", headers=system, json={
        **payload, "employee_id": people["project"],
    })
    assert_error(duplicate, 409, "conflict")
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT employee_id, action FROM admin_assignment_audit WHERE project_id = %s", (own,),
        ).fetchall() == [(people["project"], "grant")]
