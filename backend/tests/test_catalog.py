import psycopg
import pytest

from conftest import ROLE_SQL, SQL_SRC


def test_role_create_and_replace_save_actual_changes_with_basis(role_catalog):
    client, dsn, actor, own, foreign, admin, permissions = role_catalog
    read, edit = (permissions[own, name] for name in ("read", "edit"))
    create_url = f"/projects/{own}/roles"
    initial = {"name": "Читатель", "permission_ids": [read["permission_id"]]}
    invalid_requests = (
        initial, {**initial, "basis": " \t"}, {**initial, "basis": "а" * 2001},
        {**initial, "basis": "Настройка", "permission_ids": initial["permission_ids"] * 2},
    )
    for body in invalid_requests:
        assert client.post(create_url, headers=admin, json=body).status_code == 422
    foreign_id = permissions[foreign, "read"]["permission_id"]
    assert client.post(create_url, headers=admin, json={
        **initial, "basis": "Настройка", "permission_ids": [foreign_id],
    }).status_code == 404

    created = client.post(create_url, headers=admin, json={**initial, "basis": " \tПервичная настройка  "})
    assert created.status_code == 201, created.text
    role_id = created.json()["role_id"]
    url = f"/roles/{role_id}"
    change = {"name": "Редактор", "permission_ids": [edit["permission_id"]], "basis": " Смена задач "}
    updated = client.put(url, headers=admin, json=change)
    assert updated.status_code == 200, updated.text
    assert updated.json() == {
        "role_id": role_id, "project_id": own, "name": "Редактор", "permission_ids": [edit["permission_id"]],
    }
    assert client.put(url, headers=admin, json=change).json() == updated.json()
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT name FROM project_roles WHERE role_id = %s", (role_id,)).fetchall() == [
            ("Редактор",),
        ]
        assert conn.execute("SELECT permission_id FROM role_permissions WHERE role_id = %s", (role_id,)).fetchall() == [
            (edit["permission_id"],),
        ]
        assert conn.execute(
            "SELECT action, actor_employee_id, document_id, operation_id, basis "
            "FROM role_permission_audit WHERE role_id = %s ORDER BY audit_id", (role_id,),
        ).fetchall() == [
            ("grant", actor, read["document_id"], read["operation_id"], "Первичная настройка"),
            ("revoke", actor, read["document_id"], read["operation_id"], "Смена задач"),
            ("grant", actor, edit["document_id"], edit["operation_id"], "Смена задач"),
        ]

    cleared = client.put(url, headers=admin, json={**change, "permission_ids": [], "basis": "Доступ больше не нужен"})
    assert cleared.status_code == 200 and cleared.json()["permission_ids"] == []
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT count(*) FROM role_permissions WHERE role_id = %s", (role_id,)).fetchone() == (0,)
        assert conn.execute(
            "SELECT action, basis FROM role_permission_audit WHERE role_id = %s ORDER BY audit_id DESC LIMIT 1",
            (role_id,),
        ).fetchone() == ("revoke", "Доступ больше не нужен")


@pytest.mark.parametrize("replace", [False, True])
def test_role_changes_roll_back_when_audit_insert_fails(role_catalog, replace):
    client, dsn, _, own, _, admin, permissions = role_catalog
    read, edit = (permissions[own, name] for name in ("read", "edit"))
    create_url = f"/projects/{own}/roles"
    if replace:
        created = client.post(create_url, headers=admin, json={
            "name": "Читатель", "permission_ids": [read["permission_id"]], "basis": "Начальный состав",
        })
        assert created.status_code == 201, created.text
        role_id = created.json()["role_id"]

    with psycopg.connect(dsn) as conn:
        # Отзыв read и его аудит проходят, а следующая запись grant edit отклоняется.
        conn.execute(
            "ALTER TABLE role_permission_audit ADD CONSTRAINT test_fail_edit_grant "
            "CHECK (action <> 'grant' OR operation_id <> " + str(edit["operation_id"]) + ")",
        )
    if replace:
        response = client.put(f"/roles/{role_id}", headers=admin, json={
            "name": "Редактор", "permission_ids": [edit["permission_id"]], "basis": "Смена задач",
        })
    else:
        response = client.post(create_url, headers=admin, json={
            "name": "Новая роль", "permission_ids": [read["permission_id"], edit["permission_id"]], "basis": "Настройка",
        })
    assert response.status_code == 500, response.text

    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT name FROM project_roles").fetchall() == ([("Читатель",)] if replace else [])
        assert conn.execute("SELECT permission_id FROM role_permissions").fetchall() == (
            [(read["permission_id"],)] if replace else []
        )
        assert conn.execute("SELECT action, basis FROM role_permission_audit").fetchall() == (
            [("grant", "Начальный состав")] if replace else []
        )


@pytest.mark.parametrize("kind", ["documents", "permissions", "roles"])
def test_catalog_delete_cascades_and_rolls_back_on_audit_failure(role_catalog, api_headers, api, kind):
    client, dsn, actor, own, foreign, admin, permissions = role_catalog
    _, _, people = api
    system, plain = api_headers("system"), api_headers("plain")
    read, edit = (permissions[own, name] for name in ("read", "edit"))
    foreign_read = permissions[foreign, "read"]
    with psycopg.connect(dsn) as conn:
        for filename in ROLE_SQL:
            conn.execute((SQL_SRC / "role_requests" / filename).read_text(encoding="utf-8-sig"))

    def create_role(project_id, headers, permission_id):
        response = client.post(f"/projects/{project_id}/roles", headers=headers, json={
            "name": "Читатель", "permission_ids": [permission_id], "basis": "Настройка",
        })
        assert response.status_code == 201, response.text
        return response.json()["role_id"]

    role_id = create_role(own, admin, read["permission_id"])
    foreign_role = create_role(foreign, system, foreign_read["permission_id"])
    member = client.post(f"/projects/{own}/members", headers=system, json={"employee_id": people["plain"]})
    assert member.status_code == 201, member.text
    request = client.post("/role-requests", headers=plain, json={"project_id": own, "role_id": role_id})
    assert request.status_code == 201, request.text
    request_id = request.json()["request_id"]
    approved = client.post(f"/role-requests/{request_id}/decision", headers=admin, json={"decision": "approved"})
    assert approved.status_code == 200, approved.text

    local_ids = {"documents": read["document_id"], "permissions": read["permission_id"], "roles": role_id}
    foreign_ids = {
        "documents": foreign_read["document_id"], "permissions": foreign_read["permission_id"], "roles": foreign_role,
    }
    url = f"/{kind}/{local_ids[kind]}"
    assert client.delete(url, headers=plain).status_code == 403
    assert client.delete(f"/{kind}/{foreign_ids[kind]}", headers=admin).status_code == 403

    def state(conn):
        return (
            conn.execute("SELECT document_id FROM documents ORDER BY document_id").fetchall(),
            conn.execute("SELECT permission_id FROM permissions ORDER BY permission_id").fetchall(),
            conn.execute("SELECT role_id FROM project_roles ORDER BY role_id").fetchall(),
            conn.execute("SELECT role_id, permission_id FROM role_permissions ORDER BY role_id").fetchall(),
            conn.execute("SELECT request_id FROM role_requests").fetchall(),
            conn.execute("SELECT source_request_id FROM role_assignments").fetchall(),
        )

    def audit(conn):
        return (
            conn.execute(
                "SELECT action, actor_employee_id, role_id, document_id, operation_id, basis "
                "FROM role_permission_audit ORDER BY audit_id",
            ).fetchall(),
            conn.execute(
                "SELECT action, actor_employee_id, role_id, employee_id, basis "
                "FROM role_assignment_audit ORDER BY audit_id",
            ).fetchall(),
        )

    with psycopg.connect(dsn) as conn:
        before, original_audit = state(conn), audit(conn)
        if kind == "roles":
            conn.execute("ALTER TABLE role_assignment_audit ADD CONSTRAINT test_fail_delete CHECK (action <> 'revoke')")
        else:
            conn.execute("ALTER TABLE role_permission_audit ADD CONSTRAINT test_fail_delete CHECK (action <> 'revoke')")

    failed = client.delete(url, headers=admin)
    assert failed.status_code == 500, failed.text
    with psycopg.connect(dsn) as conn:
        assert state(conn) == before
        assert audit(conn) == original_audit
        if kind == "roles":
            conn.execute("ALTER TABLE role_assignment_audit DROP CONSTRAINT test_fail_delete")
        else:
            conn.execute("ALTER TABLE role_permission_audit DROP CONSTRAINT test_fail_delete")

    response = client.delete(url, headers=admin)
    assert response.status_code == 204 and response.content == b"", response.text
    assert client.delete(url, headers=admin).status_code == 404

    documents, registered, roles, composition, requests, assignments = before
    if kind == "documents":
        documents.remove((read["document_id"],))
        registered.remove((read["permission_id"],))
        registered.remove((edit["permission_id"],))
    elif kind == "permissions":
        registered.remove((read["permission_id"],))
    else:
        roles.remove((role_id,))
        requests, assignments = [], []
    composition.remove((role_id, read["permission_id"]))
    deleted_name = {"documents": "документа", "permissions": "разрешения", "roles": "роли"}
    basis = f"Удаление {deleted_name[kind]} №{local_ids[kind]}"
    with psycopg.connect(dsn) as conn:
        assert state(conn) == (documents, registered, roles, composition, requests, assignments)
        role_audit, assignment_audit = audit(conn)
    assert role_audit == original_audit[0] + [
        ("revoke", actor, role_id, read["document_id"], read["operation_id"], basis),
    ]
    assert assignment_audit == original_audit[1] + (
        [("revoke", actor, role_id, people["plain"], basis)] if kind == "roles" else []
    )


def test_write_catalog_with_project_scope_and_unique_permission_pair(api, project_scope, api_headers):
    client, dsn, _ = api
    own, foreign = project_scope
    manager, system, plain = (api_headers(actor) for actor in ("project", "system", "plain"))
    documents_url = f"/projects/{own}/documents"
    permissions_url = f"/projects/{own}/permissions"
    assert client.post(documents_url, headers=plain, json={"name": "Denied"}).status_code == 403
    assert client.post(documents_url, headers=manager, json={"name": " \t"}).status_code == 422
    assert client.post(f"/projects/{foreign}/documents", headers=manager, json={"name": "Denied"}).status_code == 403
    assert client.post("/projects/999/documents", headers=system, json={"name": "Missing"}).status_code == 404

    created = client.post(documents_url, headers=manager, json={"name": "Карточка"})
    assert created.status_code == 201, created.text
    document_id = created.json()["document_id"]
    assert created.json() == {"document_id": document_id, "project_id": own, "name": "Карточка"}
    foreign_doc = client.post(f"/projects/{foreign}/documents", headers=system, json={"name": "Чужая карточка"})
    assert foreign_doc.status_code == 201, foreign_doc.text
    foreign_id = foreign_doc.json()["document_id"]

    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT content FROM documents WHERE document_id = %s", (document_id,)).fetchone() == ("",)
        conn.execute("UPDATE documents SET content = 'Текст документа' WHERE document_id = %s", (document_id,))
        operations = dict(conn.execute("SELECT name, operation_id FROM operations").fetchall())

    renamed = client.patch(f"/documents/{document_id}", headers=manager, json={"name": "Новое название"})
    assert renamed.status_code == 200 and renamed.json() == {**created.json(), "name": "Новое название"}
    assert client.patch(f"/documents/{foreign_id}", headers=manager, json={"name": "Denied"}).status_code == 403
    assert client.patch("/documents/999", headers=system, json={"name": "Missing"}).status_code == 404

    pair = {"document_id": document_id, "operation_id": operations["read"]}
    foreign_pair = {**pair, "document_id": foreign_id}
    assert client.post(permissions_url, headers=plain, json=pair).status_code == 403
    assert client.post(permissions_url, headers=manager, json=foreign_pair).status_code == 404
    assert client.post(permissions_url, headers=system, json=foreign_pair).status_code == 404
    assert client.post(permissions_url, headers=manager, json={**pair, "operation_id": 999}).status_code == 404
    response = client.post(permissions_url, headers=manager, json=pair)
    assert response.status_code == 201, response.text
    permission_id = response.json()["permission_id"]
    assert response.json() == {"permission_id": permission_id, "project_id": own, **pair}
    repeated = client.post(permissions_url, headers=manager, json=pair)
    assert repeated.status_code == 409 and repeated.json()["code"] == "conflict"
    assert client.post(
        permissions_url, headers=manager, json={**pair, "operation_id": operations["edit"]},
    ).status_code == 201
    assert client.post(f"/projects/{foreign}/permissions", headers=system, json=foreign_pair).status_code == 201

    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT name, content FROM documents WHERE document_id = %s", (document_id,),
        ).fetchone() == ("Новое название", "Текст документа")
        assert conn.execute("SELECT name FROM documents WHERE document_id = %s", (foreign_id,)).fetchone() == (
            "Чужая карточка",
        )
        assert conn.execute(
            "SELECT permission_id FROM permissions WHERE document_id = %s AND operation_id = %s",
            (document_id, operations["read"]),
        ).fetchall() == [(permission_id,)]
        assert conn.execute("SELECT count(*) FROM role_permissions").fetchone()[0] == 0


def test_catalog_lists_with_project_scope_and_shared_operations(api, project_scope, api_headers):
    client, dsn, _ = api
    own, foreign = project_scope
    manager, system, plain = (api_headers(actor) for actor in ("project", "system", "plain"))
    with psycopg.connect(dsn) as conn:
        for path in ("document_access/views/view2.sql", "document_access/triggers/02_validation_trigger.sql"):
            conn.execute((SQL_SRC / path).read_text(encoding="utf-8-sig"))
        documents = {}
        for project_id, name in ((own, "Zebra"), (own, "Alpha"), (foreign, "Foreign")):
            documents[name] = conn.execute(
                "INSERT INTO documents (project_id, name, content) VALUES (%s, %s, 'private text') RETURNING document_id",
                (project_id, name),
            ).fetchone()[0]
        operations = dict(conn.execute("SELECT name, operation_id FROM operations").fetchall())
        permissions = {}
        for document, operation in (("Alpha", "read"), ("Zebra", "edit"), ("Foreign", "read")):
            permissions[document] = conn.execute(
                "INSERT INTO permissions (document_id, operation_id) VALUES (%s, %s) RETURNING permission_id",
                (documents[document], operations[operation]),
            ).fetchone()[0]
        roles = {}
        for project_id, name in ((own, "Writer"), (own, "Empty"), (foreign, "Foreign reader")):
            roles[name] = conn.execute(
                "INSERT INTO project_roles (project_id, name) VALUES (%s, %s) RETURNING role_id",
                (project_id, name),
            ).fetchone()[0]
        conn.execute(
            "INSERT INTO role_permissions (role_id, permission_id) VALUES (%s, %s), (%s, %s), (%s, %s)",
            (roles["Writer"], permissions["Zebra"], roles["Writer"], permissions["Alpha"],
             roles["Foreign reader"], permissions["Foreign"]),
        )

    def page(project_id, resource, headers, **filters):
        response = client.get(f"/projects/{project_id}/{resource}", headers=headers, params=filters)
        assert response.status_code == 200, response.text
        return response.json()

    assert page(own, "documents", manager, sort="name", limit=1) == {
        "items": [{"document_id": documents["Alpha"], "project_id": own, "name": "Alpha"}],
        "total": 2, "limit": 1, "offset": 0,
    }
    assert page(own, "documents", manager, offset=2) == {"items": [], "total": 2, "limit": 50, "offset": 2}
    expected_operations = [{"operation_id": operations[name], "name": name} for name in ("edit", "read")]
    assert page(own, "operations", manager, sort="name")["items"] == expected_operations
    assert page(foreign, "operations", system, sort="name")["items"] == expected_operations
    assert page(own, "permissions", manager, document_id=documents["Alpha"])["items"] == [{
        "permission_id": permissions["Alpha"], "project_id": own, "document_id": documents["Alpha"],
        "operation_id": operations["read"], "operation_name": "read", "document_name": "Alpha",
    }]
    assert page(own, "permissions", manager, document_id=documents["Foreign"])["total"] == 0
    def details(project, name, operation):
        return {"project_id": project, "document_id": documents[name], "document_name": name,
                "permission_id": permissions[name], "operation_id": operations[operation], "operation_name": operation}

    assert page(own, "permissions", manager, role_id=roles["Empty"])["total"] == 0
    assert page(own, "permissions", manager, role_id=roles["Foreign reader"])["total"] == 0
    assert page(own, "permissions", manager, role_id=roles["Writer"], offset=1, limit=1)["items"] == [
        details(own, "Zebra", "edit")
    ]
    assert page(own, "roles", manager, sort="name")["items"] == [
        {"role_id": roles["Empty"], "project_id": own, "name": "Empty", "permission_ids": [], "permissions": []},
        {"role_id": roles["Writer"], "project_id": own, "name": "Writer",
         "permissions": [details(own, "Alpha", "read"), details(own, "Zebra", "edit")],
         "permission_ids": sorted([permissions["Alpha"], permissions["Zebra"]])},
    ]
    assert page(foreign, "roles", system)["items"] == [
        {"role_id": roles["Foreign reader"], "project_id": foreign, "name": "Foreign reader",
         "permission_ids": [permissions["Foreign"]], "permissions": [details(foreign, "Foreign", "read")]},
    ]

    paths = client.get("/openapi.json").json()["paths"]
    assert "post" not in paths["/projects/{project_id}/operations"]
    assert "/operations/{operation_id}" not in paths
    for resource in ("documents", "operations", "permissions", "roles"):
        assert client.get(f"/projects/{own}/{resource}", headers=plain).status_code == 403
        assert client.get(f"/projects/{foreign}/{resource}", headers=manager).status_code == 403
        assert client.get(f"/projects/999/{resource}", headers=system).status_code == 404
        assert client.get(f"/projects/{own}/{resource}", headers=manager, params={"sort": "unknown"}).status_code == 422
