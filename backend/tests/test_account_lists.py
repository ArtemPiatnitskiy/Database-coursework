import psycopg


def test_member_list_returns_current_full_name_for_authorized_project(api_headers, api, project_scope):
    client, dsn, people = api
    system = api_headers("system")
    project_admin = api_headers("project")
    own, foreign = project_scope
    employee = people["plain"]
    created = client.post(f"/projects/{own}/members", headers=system, json={"employee_id": employee})
    assert created.status_code == 201, created.text
    member = created.json()
    assert set(member) == {"member_id", "employee_id", "project_id"}
    other_membership = client.post(f"/projects/{foreign}/members", headers=system, json={"employee_id": employee})
    assert other_membership.status_code == 201, other_membership.text

    renamed = client.patch(f"/employees/{employee}", headers=system, json={"full_name": "Иван Сергеевич Орлов"})
    assert renamed.status_code == 200, renamed.text
    with psycopg.connect(dsn) as conn:
        rows = conn.execute(
            "SELECT member_id, project_id, full_name FROM v_project_members_display WHERE employee_id = %s",
            (employee,),
        ).fetchall()
    assert set(rows) == {
        (member["member_id"], own, "Иван Сергеевич Орлов"),
        (other_membership.json()["member_id"], foreign, "Иван Сергеевич Орлов"),
    }

    response = client.get(
        f"/projects/{own}/members", headers=project_admin, params={"employee_id": employee, "limit": 1},
    )
    assert response.status_code == 200, response.text
    assert response.json() == {
        "items": [{**member, "full_name": "Иван Сергеевич Орлов"}],
        "total": 1,
        "limit": 1,
        "offset": 0,
    }
    assert client.get(f"/projects/{foreign}/members", headers=project_admin).status_code == 403


def test_admin_list_returns_current_names_for_project_and_global_assignments(api_headers, api, project_scope):
    client, dsn, people = api
    system = api_headers("system")
    own, _ = project_scope
    employee = people["project"]
    project_name = "Архив проектов"
    full_name = "Мария Андреевна Волкова"
    assert client.patch(f"/employees/{employee}", headers=system, json={"full_name": full_name}).status_code == 200
    assert client.patch(f"/projects/{own}", headers=system, json={"name": project_name}).status_code == 200

    response = client.get("/admin-assignments", headers=system, params={
        "employee_id": employee, "project_id": own, "limit": 1,
    })
    assert response.status_code == 200, response.text
    assert response.json()["total"] == 1
    [assignment] = response.json()["items"]
    assert assignment["admin_role"] == "project_admin"
    assert assignment["full_name"] == full_name
    assert assignment["project_name"] == project_name
    assert assignment["project_id"] == own

    granted = client.post("/admin-assignments", headers=api_headers("super"), json={
        "employee_id": employee, "admin_role": "system_admin",
    })
    assert granted.status_code == 201, granted.text
    assert set(granted.json()) == {"admin_assignment_id", "employee_id", "admin_role", "project_id", "assigned_at"}

    with psycopg.connect(dsn) as conn:
        rows = conn.execute(
            """
            SELECT admin_assignment_id, full_name, project_id, project_name
            FROM v_admin_assignments_display WHERE employee_id = %s
            """,
            (employee,),
        ).fetchall()
    assert set(rows) == {
        (assignment["admin_assignment_id"], full_name, own, project_name),
        (granted.json()["admin_assignment_id"], full_name, None, None),
    }

    response = client.get("/admin-assignments", headers=system, params={"employee_id": employee})
    assert response.status_code == 200, response.text
    assert response.json()["total"] == 2
    grants = {item["admin_role"]: item for item in response.json()["items"]}
    assert grants["project_admin"] == assignment
    assert grants["system_admin"] == {**granted.json(), "full_name": full_name, "project_name": None}
    assert grants["system_admin"]["project_id"] is None
    assert client.get("/admin-assignments", headers=api_headers("plain")).status_code == 403
