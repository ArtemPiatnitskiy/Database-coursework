import psycopg

from conftest import ROLE_SQL, SQL_SRC


def test_effective_permissions_follow_current_roles_and_superadmin_scope(role_catalog, api_headers, api):
    client, dsn, _, own, foreign, manager, permissions = role_catalog
    _, _, people = api
    system, superadmin, employee = (api_headers(actor) for actor in ("system", "super", "plain"))
    url = "/me/permissions"
    with psycopg.connect(dsn) as conn:
        for filename in ROLE_SQL:
            conn.execute((SQL_SRC / "role_requests" / filename).read_text(encoding="utf-8-sig"))

    def page(headers, **params):
        response = client.get(url, headers=headers, params=params)
        assert response.status_code == 200, response.text
        return response.json()

    assert client.get(url).status_code == 401
    assert page(manager)["total"] == page(system)["total"] == page(employee)["total"] == 0
    member = client.post(f"/projects/{own}/members", headers=system, json={"employee_id": people["plain"]})
    assert member.status_code == 201, member.text
    member_id = member.json()["member_id"]

    def grant(name, operation):
        role = client.post(f"/projects/{own}/roles", headers=manager, json={
            "name": name, "permission_ids": [permissions[own, operation]["permission_id"]],
            "basis": "Настройка роли",
        })
        assert role.status_code == 201, role.text
        assignment = client.post("/role-assignments", headers=manager, json={
            "project_id": own, "member_id": member_id, "role_id": role.json()["role_id"],
            "basis": "Доступ по задаче",
        })
        assert assignment.status_code == 201, assignment.text
        return assignment.json()["assignment_id"]

    def effective(project, operation):
        return {"project_id": project, "document_id": permissions[project, operation]["document_id"],
                "operation": operation, "document_name": "План",
                "project_name": "Managed by project admin" if project == own else "Other project"}

    grant("Редактор", "edit")
    assert page(employee)["items"] == [effective(own, "edit")]
    first = grant("Читатель", "read")
    second = grant("Второй читатель", "read")
    assert page(employee) == {
        "items": [effective(own, "edit"), effective(own, "read")], "total": 2, "limit": 50, "offset": 0,
    }
    assert page(employee, project_id=foreign)["total"] == 0
    assert page(employee, limit=1, offset=1)["items"] == [effective(own, "read")]

    response = client.post(f"/projects/{foreign}/documents", headers=system, json={"name": "Без разрешений"})
    assert response.status_code == 201, response.text
    assert page(superadmin, sort="-document_id")["items"] == [
        effective(foreign, "edit"), effective(foreign, "read"), effective(own, "edit"), effective(own, "read"),
    ]
    assert page(superadmin, project_id=foreign)["total"] == 2
    for assignment_id, remaining in (
        (first, [effective(own, "edit"), effective(own, "read")]),
        (second, [effective(own, "edit")]),
    ):
        response = client.delete(
            f"/role-assignments/{assignment_id}", headers=manager, params={"basis": "Работа завершена"},
        )
        assert response.status_code == 204, response.text
        assert page(employee)["items"] == remaining


def test_document_content_checks_read_and_edit_independently(role_catalog, api_headers, api):
    client, dsn, _, own, foreign, manager, permissions = role_catalog
    _, _, people = api
    employee, system, superadmin = (api_headers(actor) for actor in ("plain", "system", "super"))
    document = permissions[own, "read"]["document_id"]
    url = f"/documents/{document}/content"
    response = client.post(f"/projects/{own}/members", headers=system, json={"employee_id": people["plain"]})
    assert response.status_code == 201, response.text
    member = response.json()["member_id"]

    def check_permissions(*expected):
        response = client.get("/me/permissions", headers=employee, params={"project_id": own})
        assert response.status_code == 200
        assert sorted(item["operation"] for item in response.json()["items"]) == sorted(expected)
        with psycopg.connect(dsn) as conn:
            for operation in ("read", "edit", "unknown"):
                allowed = conn.execute(
                    "SELECT employee_has_document_access(%s, %s, %s)",
                    (people["plain"], document, operation),
                ).fetchone()[0]
                assert allowed is (operation in expected)

    def assign(operation):
        response = client.post(f"/projects/{own}/roles", headers=manager, json={
            "name": operation, "permission_ids": [permissions[own, operation]["permission_id"]],
            "basis": "Настройка роли",
        })
        assert response.status_code == 201, response.text
        role_id = response.json()["role_id"]
        with psycopg.connect(dsn) as conn:
            return conn.execute(
                "INSERT INTO role_assignments (member_id, role_id) VALUES (%s, %s) RETURNING assignment_id",
                (member, role_id),
            ).fetchone()[0]

    assert client.get(url).status_code == 401
    assert client.get(url, headers=manager).status_code == 403
    assert client.put(url, headers=system, json={"content": "Запрещено"}).status_code == 403
    initial = "Исходный текст\nВторая строка"
    response = client.put(url, headers=superadmin, json={"content": initial})
    assert response.status_code == 200 and response.json() == {"document_id": document, "content": initial}

    check_permissions()
    reader = assign("read")
    check_permissions("read")
    response = client.get(url, headers=employee)
    assert response.status_code == 200 and response.json()["content"] == initial
    assert client.put(url, headers=employee, json={"content": "Запрещено"}).status_code == 403
    assert client.get(url, headers=employee).json()["content"] == initial

    foreign_id = permissions[foreign, "read"]["document_id"]
    foreign_url = f"/documents/{foreign_id}/content"
    blocked = client.get(foreign_url, headers=employee)
    missing = client.get("/documents/999/content", headers=employee)
    assert blocked.status_code == missing.status_code == 403
    assert blocked.json()["message"] == missing.json()["message"]
    assert client.put(foreign_url, headers=employee, json={"content": "Запрещено"}).status_code == 403
    assert client.put("/documents/999/content", headers=employee, json={"content": "Запрещено"}).status_code == 403

    editor = assign("edit")
    check_permissions("read", "edit")
    changed = client.put(url, headers=employee, json={"content": "Изменено"})
    assert changed.status_code == 200 and client.get(url, headers=employee).json() == changed.json()
    with psycopg.connect(dsn) as conn:
        conn.execute("DELETE FROM role_assignments WHERE assignment_id = %s", (reader,))
    check_permissions("edit")
    assert client.get(url, headers=employee).status_code == 403
    cleared = client.put(url, headers=employee, json={"content": ""})
    assert cleared.status_code == 200 and cleared.json() == {"document_id": document, "content": ""}
    assert client.put(url, headers=employee, json={"content": "invalid\0"}).status_code == 422
    with psycopg.connect(dsn) as conn:
        conn.execute("DELETE FROM role_assignments WHERE assignment_id = %s", (editor,))
    check_permissions()
    assert client.put(url, headers=employee, json={"content": "Запрещено"}).status_code == 403
    assert client.get(url, headers=superadmin).json() == cleared.json()
    unregistered = client.post(f"/projects/{own}/documents", headers=manager, json={"name": "Черновик без прав"})
    assert unregistered.status_code == 201, unregistered.text
    draft_url = f"/documents/{unregistered.json()['document_id']}/content"
    assert client.get(draft_url, headers=superadmin).status_code == 403
    assert client.put(draft_url, headers=superadmin, json={"content": ""}).status_code == 403
