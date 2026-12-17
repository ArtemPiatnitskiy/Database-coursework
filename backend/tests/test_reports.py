def test_role_usage_counts_sorting_and_project_scope(role_catalog, api_headers):
    client, _, _, own, foreign, manager, permissions = role_catalog
    system, superadmin, employee = (api_headers(actor) for actor in ("system", "super", "plain"))
    url = f"/projects/{own}/reports/role-usage"

    def create_role(project, headers, name, *operations):
        response = client.post(f"/projects/{project}/roles", headers=headers, json={
            "name": name, "permission_ids": [permissions[project, op]["permission_id"] for op in operations],
            "basis": "Настройка роли",
        })
        assert response.status_code == 201, response.text
        return response.json()["role_id"]

    empty = create_role(own, manager, "Пустая")
    reader = create_role(own, manager, "Читатель", "read")
    editor = create_role(own, manager, "Редактор", "read", "edit")
    other = create_role(foreign, system, "Другая роль", "edit")

    def row(role_id, name, read, edit, total):
        return {
            "project_id": own, "project_name": "Managed by project admin",
            "role_id": role_id, "role_name": name,
            "read_documents": read, "edit_documents": edit, "accessible_documents": total,
        }

    rows = [
        row(empty, "Пустая", 0, 0, 0),
        row(reader, "Читатель", 1, 0, 1),
        row(editor, "Редактор", 1, 1, 1),
    ]

    def page(path, headers, **filters):
        response = client.get(path, headers=headers, params=filters)
        assert response.status_code == 200, response.text
        return response.json()

    assert client.get(url).status_code == 401
    assert client.get(url, headers=employee).status_code == 403
    assert client.get(f"/projects/{foreign}/reports/role-usage", headers=manager).status_code == 403
    assert client.get("/projects/999/reports/role-usage", headers=system).status_code == 404
    assert client.get(url, headers=manager, params={"sort": "name"}).status_code == 422
    assert page(url, manager)["items"] == rows
    assert page(url, system)["items"] == rows
    assert page(f"/projects/{foreign}/reports/role-usage", superadmin)["items"] == [
        {**row(other, "Другая роль", 0, 1, 1), "project_id": foreign, "project_name": "Other project"},
    ]
    assert client.get(url, headers=manager, params={"sort": "-active_assignment_count"}).status_code == 422
    assert page(url, manager, sort="-accessible_documents", limit=1) == {
        "items": [rows[1]], "total": 3, "limit": 1, "offset": 0,
    }
    assert page(url, manager, sort="-accessible_documents", limit=1, offset=1)["items"] == [rows[2]]
    assert page(url, manager, offset=3) == {"items": [], "total": 3, "limit": 50, "offset": 3}
