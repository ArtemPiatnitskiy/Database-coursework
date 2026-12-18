import psycopg
import pytest
from psycopg.rows import dict_row

from conftest import ROLE_SQL, SQL_SRC, sign_token


@pytest.fixture
def request_case(api, project_scope):
    client, dsn, people = api
    project_id, _ = project_scope
    with psycopg.connect(dsn) as conn:
        for filename in ROLE_SQL:
            conn.execute((SQL_SRC / "role_requests" / filename).read_text(encoding="utf-8-sig"))
        member_id = conn.execute(
            "INSERT INTO project_members (employee_id, project_id) VALUES (%s, %s) RETURNING member_id",
            (people["plain"], project_id),
        ).fetchone()[0]
        role_id = conn.execute(
            "INSERT INTO project_roles (project_id, name) VALUES (%s, 'Reader') RETURNING role_id",
            (project_id,),
        ).fetchone()[0]
    return client, dsn, people, member_id, {"project_id": project_id, "role_id": role_id}


@pytest.mark.parametrize("fail_audit", [False, True])
def test_approval_commits_all_three_changes_or_rolls_them_back(request_case, api_headers, fail_audit):
    client, dsn, people, member_id, body = request_case
    response = client.post("/role-requests", headers=api_headers("plain"), json=body)
    assert response.status_code == 201, response.text
    pending = response.json()
    request_id = pending["request_id"]
    assert pending["status"] == "pending" and pending["member_id"] == member_id

    url = f"/role-requests/{request_id}/decision"
    decision = {"decision": "approved", "comment": "Нужен доступ для проекта"}
    assert client.post(url, headers=api_headers("plain"), json=decision).status_code == 403
    if fail_audit:
        with psycopg.connect(dsn) as conn:
            conn.execute("ALTER TABLE role_assignment_audit ADD CONSTRAINT test_fail_audit CHECK (false)")

    response = client.post(url, headers=api_headers("project"), json=decision)
    assert response.status_code == (500 if fail_audit else 200), response.text

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        request = conn.execute(
            "SELECT status, decided_at, decided_by_employee_id, decided_by_name, comment "
            "FROM role_requests WHERE request_id = %s",
            (request_id,),
        ).fetchone()
        assignments = conn.execute("SELECT * FROM role_assignments").fetchall()
        audit = conn.execute("SELECT * FROM role_assignment_audit").fetchall()

    if fail_audit:
        assert request == {
            "status": "pending", "decided_at": None, "decided_by_employee_id": None,
            "decided_by_name": None, "comment": None,
        }
        assert assignments == audit == []
        return

    assert request["status"] == "approved"
    assert request["decided_by_employee_id"] == people["project"]
    assert request["decided_by_name"] == "project"
    assert request["comment"] == decision["comment"]
    assignment, = assignments
    assert assignment["member_id"] == member_id
    assert assignment["role_id"] == body["role_id"]
    assert assignment["source_request_id"] == request_id
    assert assignment["assigned_at"] == request["decided_at"]
    event, = audit
    assert event["action"] == "grant"
    assert event["basis_request_id"] == request_id
    assert event["actor_employee_id"] == people["project"]
    assert event["employee_id"] == people["plain"]
    assert event["role_id"] == body["role_id"]
    assert event["basis"] == decision["comment"]
    result = response.json()
    assert result["request"]["status"] == "approved"
    assert result["assignment"]["assignment_id"] == assignment["assignment_id"]
    assert result["assignment"]["member_id"] == member_id
    assert result["assignment"]["source_request_id"] == request_id
    project = f"/projects/{body['project_id']}"
    headers = api_headers("project")
    listing = client.get(f"{project}/role-assignments", headers=headers, params={"employee_id": people["plain"]})
    assert listing.json()["items"] == [result["assignment"]]
    report = client.get(f"{project}/reports/roles/current", headers=headers)
    row, = report.json()["items"]
    assert row["source_request_id"] == request_id
    assert row["source_description"] == str(request_id)
    assert "member_id" not in row
    assert client.post(url, headers=api_headers("project"), json=decision).status_code == 409
    assert client.post("/role-requests", headers=api_headers("plain"), json=body).status_code == 409


def test_rejection_and_request_errors(request_case, api_headers):
    client, dsn, _, _, body = request_case
    plain, manager = api_headers("plain"), api_headers("project")
    assert client.post("/role-requests", json=body).status_code == 401
    assert client.post("/role-requests", headers=plain, json={**body, "reason": " \t"}).status_code == 422
    assert client.post("/role-requests", headers=plain, json={**body, "role_id": 999}).status_code == 404
    response = client.post("/role-requests", headers=plain, json={**body, "reason": "Для проекта"})
    assert response.status_code == 201, response.text
    request_id = response.json()["request_id"]
    url = f"/role-requests/{request_id}/decision"
    rejection = {"decision": "rejected", "comment": "Роль не требуется"}
    assert client.post("/role-requests/999/decision", headers=manager, json=rejection).status_code == 404
    assert client.post(url, headers=manager, json={"decision": "rejected"}).status_code == 422
    response = client.post(url, headers=manager, json=rejection)
    assert response.status_code == 200, response.text
    assert response.json()["request"]["status"] == "rejected"
    assert response.json()["assignment"] is None
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT count(*) FROM role_assignments").fetchone()[0] == 0
        assert conn.execute("SELECT count(*) FROM role_assignment_audit").fetchone()[0] == 0


def test_direct_grant_and_revoke_with_basis_and_audit(request_case, api_headers):
    client, dsn, people, member_id, target = request_case
    manager, plain = api_headers("project"), api_headers("plain")
    grant_url = "/role-assignments"
    body = {**target, "member_id": member_id}
    for invalid in (body, {**body, "basis": " \t"}, {**body, "basis": "а" * 2001}):
        assert client.post(grant_url, headers=manager, json=invalid).status_code == 422
    grant_body = {**body, "basis": " \tДля работы с документом  "}
    assert client.post(grant_url, headers=plain, json=grant_body).status_code == 403
    assert client.post(grant_url, headers=manager, json={**grant_body, "project_id": 999}).status_code == 404
    assert client.post(grant_url, headers=manager, json={**grant_body, "role_id": 999}).status_code == 404
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT count(*) FROM role_assignments").fetchone()[0] == 0
        assert conn.execute("SELECT count(*) FROM role_assignment_audit").fetchone()[0] == 0

    response = client.post(grant_url, headers=manager, json=grant_body)
    assert response.status_code == 201, response.text
    assignment = response.json()
    assignment_id = assignment["assignment_id"]
    assert assignment["source_request_id"] is None
    assert {key: assignment[key] for key in body} == body
    assert client.post(grant_url, headers=manager, json=grant_body).status_code == 409
    revoke_url = f"{grant_url}/{assignment_id}"
    revoke_basis = {"basis": "  Работа завершена \t"}
    assert client.delete(revoke_url, headers=manager).status_code == 422
    assert client.delete(revoke_url, headers=manager, params={"basis": " \t"}).status_code == 422
    assert client.delete(revoke_url, headers=manager, params={"basis": "а" * 2001}).status_code == 422
    assert client.delete(revoke_url, headers=plain, params=revoke_basis).status_code == 403

    with psycopg.connect(dsn) as conn:
        conn.execute(
            "ALTER TABLE role_assignment_audit ADD CONSTRAINT test_fail_revoke CHECK (action <> 'revoke')",
        )
    assert client.delete(revoke_url, headers=manager, params=revoke_basis).status_code == 500
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT assignment_id FROM role_assignments").fetchall() == [(assignment_id,)]
        assert conn.execute("SELECT action FROM role_assignment_audit").fetchall() == [("grant",)]
        conn.execute("ALTER TABLE role_assignment_audit DROP CONSTRAINT test_fail_revoke")

    response = client.delete(revoke_url, headers=manager, params=revoke_basis)
    assert response.status_code == 204 and response.content == b"", response.text
    assert client.delete(revoke_url, headers=manager, params=revoke_basis).status_code == 404
    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute("SELECT count(*) AS total FROM role_assignments").fetchone()["total"] == 0
        audit = conn.execute(
            "SELECT action, actor_employee_id, employee_id, role_id, basis_request_id, basis "
            "FROM role_assignment_audit ORDER BY audit_id",
        ).fetchall()
    expected = {
        "actor_employee_id": people["project"], "employee_id": people["plain"],
        "role_id": body["role_id"], "basis_request_id": None,
    }
    assert audit == [
        {**expected, "action": "grant", "basis": "Для работы с документом"},
        {**expected, "action": "revoke", "basis": "Работа завершена"},
    ]


@pytest.fixture
def other_admin(api, project_scope, api_headers, jwt_key):
    client, _, _ = api
    _, foreign = project_scope
    system = api_headers("system")
    employee = client.post("/employees", headers=system, json={"full_name": "Другой администратор"})
    assert employee.status_code == 201, employee.text
    other_id = employee.json()["employee_id"]
    response = client.post(f"/projects/{foreign}/members", headers=system, json={"employee_id": other_id})
    assert response.status_code == 201, response.text
    response = client.post("/admin-assignments", headers=system, json={
        "employee_id": other_id, "project_id": foreign, "admin_role": "project_admin",
    })
    assert response.status_code == 201, response.text
    return {"Authorization": f"Bearer {sign_token(other_id, jwt_key)}"}


@pytest.mark.parametrize("state", ["pending", "approved", "rejected", "pending_with_assignment"])
def test_foreign_request_decision_is_forbidden(request_case, api_headers, other_admin, state):
    client, _, _, member_id, body = request_case
    manager = api_headers("project")
    response = client.post("/role-requests", headers=api_headers("plain"), json=body)
    assert response.status_code == 201, response.text
    url = f"/role-requests/{response.json()['request_id']}/decision"
    if state == "pending_with_assignment":
        grant = {**body, "member_id": member_id, "basis": "Для работы"}
        assert client.post("/role-assignments", headers=manager, json=grant).status_code == 201
    elif state != "pending":
        result = client.post(url, headers=manager, json={"decision": state, "comment": "Решение"})
        assert result.status_code == 200, result.text

    for decision in ("approved", "rejected"):
        result = client.post(url, headers=other_admin, json={"decision": decision, "comment": "Решение"})
        assert result.status_code == 403, result.text
        assert result.json()["code"] == "forbidden"


def test_request_lifecycle_in_lists_and_cross_project_scope(request_case, project_scope, api_headers, other_admin):
    client, _, people, _, body = request_case
    own, foreign = project_scope
    manager, applicant, system = (api_headers(actor) for actor in ("project", "plain", "system"))


    personal = "/me/role-requests"
    requests = f"/projects/{own}/role-requests"
    assignments = f"/projects/{own}/role-assignments"

    def page(url, headers, **filters):
        response = client.get(url, headers=headers, params=filters)
        assert response.status_code == 200, response.text
        return response.json()

    response = client.post("/role-requests", headers=applicant, json=body)
    assert response.status_code == 201, response.text
    pending = response.json()
    request_id = pending["request_id"]
    second = client.post("/role-requests", headers=manager, json=body)
    assert second.status_code == 201, second.text
    other_request = second.json()
    assert page(personal, applicant, project_id=own, status="pending")["items"] == [pending]
    assert page(personal, applicant, project_id=foreign)["total"] == 0
    assert page(personal, other_admin, project_id=own)["total"] == 0
    assert page(requests, manager, status="pending", sort="submitted_at", limit=1) == {
        "items": [pending], "total": 2, "limit": 1, "offset": 0,
    }
    assert page(requests, manager, sort="submitted_at", limit=1, offset=1)["items"] == [other_request]
    assert page(requests, system)["items"] == [other_request, pending]
    assert page(assignments, manager)["total"] == 0
    assert client.get(requests, headers=applicant).status_code == 403
    assert client.get(f"/projects/999/role-requests", headers=system).status_code == 404

    response = client.post(f"/role-requests/{request_id}/decision", headers=manager, json={"decision": "approved"})
    assert response.status_code == 200, response.text
    approved, assignment = response.json()["request"], response.json()["assignment"]
    assert approved["status"] == "approved"
    assert assignment["source_request_id"] == request_id
    assert page(personal, applicant, status="approved")["items"] == [approved]
    assert page(requests, manager, status="approved")["items"] == [approved]
    assert page(assignments, manager, employee_id=people["plain"], active=True)["items"] == [assignment]
    assert page(assignments, manager, employee_id=people["project"])["total"] == 0
    assert page(assignments, manager, active=False)["total"] == 0
    assert page(assignments, manager, offset=1)["total"] == 1
    assert page(assignments, manager, offset=1)["items"] == []

    for collection in ("role-requests", "role-assignments"):
        response = client.get(f"/projects/{own}/{collection}", headers=other_admin)
        assert response.status_code == 403 and response.json()["code"] == "forbidden"
        assert page(f"/projects/{foreign}/{collection}", other_admin)["total"] == 0

    response = client.delete(
        f"/role-assignments/{assignment['assignment_id']}", headers=manager, params={"basis": "Работа завершена"},
    )
    assert response.status_code == 204, response.text
    assert page(assignments, manager)["total"] == 0
    assert page(requests, manager, status="approved")["items"] == [approved]
    assert page(personal, applicant, status="approved")["items"] == [approved]


def test_author_edits_reason_then_cancels(request_case, api_headers):
    client, dsn, _, _, body = request_case
    owner, manager = api_headers("plain"), api_headers("project")
    original = client.post("/role-requests", headers=owner, json={**body, "reason": "Старый текст"}).json()
    path = f"/role-requests/{original['request_id']}"
    assert client.patch(path, headers=manager, json={"reason": "Чужая"}).status_code == 403
    assert client.post(path + "/cancel", headers=manager).status_code == 403
    for changes in ({}, {"reason": "  "}, {"reason": "x", "role_id": 8}, {"reason": "x" * 2001}):
        assert client.patch(path, headers=owner, json=changes).status_code == 422
    edited = client.patch(path, headers=owner, json={"reason": "Новый текст"}).json()
    assert edited["updated_at"] and edited["reason"] == "Новый текст"
    assert edited["submitted_at"] == original["submitted_at"]
    assert client.patch(path, headers=owner, json={"reason": "Новый текст"}).json() == edited
    assert client.patch(path, headers=owner, json={"reason": None}).json()["reason"] is None
    cancelled = client.post(path + "/cancel", headers=owner).json()
    assert cancelled["cancelled_at"] and cancelled["status"] == "cancelled"
    assert cancelled["decided_at"] is None and cancelled["decided_by_employee_id"] is None
    assert client.get("/me/role-requests?status=cancelled", headers=owner).json()["items"] == [cancelled]
    assert client.get("/me/role-requests?status=pending", headers=owner).json()["total"] == 0
    assert client.post(path + "/cancel", headers=owner).status_code == 409
    assert client.patch(path, headers=owner, json={"reason": "Повтор"}).status_code == 409
    assert client.post(path + "/decision", headers=manager, json={"decision": "approved"}).status_code == 409
    assert client.post("/role-requests/999/cancel", headers=owner).status_code == 404
    with psycopg.connect(dsn) as conn:
        assert conn.execute("SELECT count(*) FROM role_assignments").fetchone()[0] == 0
        conn.execute((SQL_SRC / "role_requests/views/monthly.sql").read_text())
        stats = conn.execute("SELECT submitted_count, cancelled_count, pending_end_of_month, "
                             "average_review_interval FROM mv_monthly_role_request_stats").fetchall()
        assert stats == [(1, 1, 0, None)]


@pytest.mark.parametrize("decision", ["approved", "rejected"])
def test_author_cannot_change_reviewed_request(request_case, api_headers, decision):
    client, _, _, _, body = request_case
    owner, manager = api_headers("plain"), api_headers("project")
    rid = client.post("/role-requests", headers=owner, json=body).json()["request_id"]
    path = f"/role-requests/{rid}"
    assert client.post(path + "/decision", headers=manager,
                       json={"decision": decision, "comment": "Проверка"}).status_code == 200
    assert client.post(path + "/cancel", headers=owner).status_code == 409
    assert client.patch(path, headers=owner, json={"reason": "Поздно"}).status_code == 409


def test_cancel_races_approval(request_case, api_headers):
    from concurrent.futures import ThreadPoolExecutor
    from threading import Barrier

    client, dsn, _, _, body = request_case
    owner, manager = api_headers("plain"), api_headers("project")
    rid = client.post("/role-requests", headers=owner, json=body).json()["request_id"]
    ready = Barrier(2)

    def send(action, headers, payload):
        ready.wait(timeout=5)
        return client.post(f"/role-requests/{rid}/{action}", headers=headers, json=payload).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        cancel = pool.submit(send, "cancel", owner, None)
        approve = pool.submit(send, "decision", manager, {"decision": "approved"})
        assert sorted([cancel.result(timeout=10), approve.result(timeout=10)]) == [200, 409]
    with psycopg.connect(dsn) as conn:
        status = conn.execute("SELECT status FROM role_requests WHERE request_id=%s", (rid,)).fetchone()[0]
        assert status == ("cancelled" if cancel.result() == 200 else "approved")
        count = int(status == "approved")
        assert conn.execute("SELECT count(*) FROM role_assignments").fetchone()[0] == count
        assert conn.execute("SELECT count(*) FROM role_assignment_audit").fetchone()[0] == count


def test_cancellation_in_next_month_keeps_submission(request_case, api_headers):
    client, dsn, _, _, body = request_case
    owner = api_headers("plain")
    rid = client.post("/role-requests", headers=owner, json=body).json()["request_id"]
    with psycopg.connect(dsn) as conn:
        conn.execute("UPDATE role_requests SET submitted_at = "
                     "date_trunc('month', now(), 'Europe/Moscow') - interval '1 day' WHERE request_id=%s", (rid,))
    assert client.post(f"/role-requests/{rid}/cancel", headers=owner).status_code == 200
    with psycopg.connect(dsn) as conn:
        conn.execute((SQL_SRC / "role_requests/views/monthly.sql").read_text())
        stats = conn.execute("SELECT submitted_count, cancelled_count, pending_end_of_month, "
                             "average_review_interval FROM mv_monthly_role_request_stats ORDER BY month_start")
        assert stats.fetchall() == [(1, 0, 1, None), (0, 1, 0, None)]
