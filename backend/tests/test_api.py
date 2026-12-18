import asyncio

import asyncpg
from conftest import async_dsn
import psycopg
import pytest
from psycopg.rows import dict_row

from app import db


def test_account_routes_with_real_commits(api_headers, api):
    client, dsn, people = api
    system, project_admin, plain = (api_headers(token) for token in ("system", "project", "plain"))
    assert client.post("/employees", headers=plain, json={"full_name": "Denied"}).status_code == 403
    response = client.post("/employees", headers=system, json={"full_name": "New employee"})
    assert response.status_code == 201, response.text
    employee = response.json()["employee_id"]
    assert client.patch(f"/employees/{employee}", headers=system,
                        json={"full_name": "renamed employee"}).status_code == 200
    assert client.get("/employees", headers=project_admin).status_code == 403
    response = client.get("/employees", headers=system, params={"limit": 1, "offset": 1, "sort": "full_name"})
    assert response.status_code == 200
    assert response.json()["total"] == 5
    assert response.json()["items"][0]["full_name"] == "project"

    response = client.post("/projects", headers=system, json={"name": "First"})
    assert response.status_code == 201, response.text
    first = response.json()["project_id"]
    assert client.patch(f"/projects/{first}", headers=system, json={"name": "Renamed"}).status_code == 200
    assert client.post("/projects", headers=system, json={"name": "Renamed"}).status_code == 409
    second = client.post("/projects", headers=system, json={"name": "Second"}).json()["project_id"]

    members_url = f"/projects/{first}/members"
    target = {"employee_id": people["project"]}
    assert client.post(members_url, headers=system, json=target).status_code == 201
    assert client.post(members_url, headers=system, json=target).status_code == 409
    assert client.get(f"/projects/{second + 1000}/members", headers=system).status_code == 404

    grant = {**target, "admin_role": "project_admin", "project_id": first}
    response = client.post("/admin-assignments", headers=system, json=grant)
    assert response.status_code == 201, response.text
    assignment = response.json()["admin_assignment_id"]
    assert client.post("/admin-assignments", headers=system, json=grant).status_code == 409
    assert client.post("/admin-assignments", headers=system, json={
        "employee_id": employee, "admin_role": "project_admin", "project_id": first,
    }).status_code == 404
    assert client.post("/admin-assignments", headers=system, json={
        "employee_id": employee, "admin_role": "project_admin",
    }).status_code == 422

    response = client.get("/projects", headers=project_admin)
    assert response.json()["items"] == [{"project_id": first, "name": "Renamed"}]
    assert client.get(f"/projects/{second}/members", headers=project_admin).status_code == 403
    response = client.get(members_url, headers=project_admin, params={"employee_id": people["project"]})
    assert response.json()["total"] == 1
    assert response.json()["items"][0]["employee_id"] == people["project"]
    response = client.get(members_url, headers=project_admin, params={"offset": 2})
    assert response.json() == {"items": [], "total": 1, "limit": 50, "offset": 2}
    assert client.get("/admin-assignments", headers=project_admin).status_code == 403
    assert client.delete(f"/admin-assignments/{assignment + 1000}", headers=plain).status_code == 403

    response = client.get("/admin-assignments", headers=system, params={"project_id": first, "limit": 1})
    assert response.json()["total"] == 1
    assert response.json()["items"][0]["admin_assignment_id"] == assignment
    assert client.get("/admin-assignments", headers=api_headers("super"), params={"active": "false"}).json()["total"] == 0

    url = "/reports/project-administration"
    assert client.get(url, headers=project_admin).status_code == 403
    response = client.get(url, headers=system, params={"limit": 2})
    assert response.status_code == 200
    assert response.json()["items"] == [
        {"project_id": first, "project_name": "Renamed", "member_count": 1,
         "project_admin_count": 1, "members_per_project_admin": 1.0},
        {"project_id": second, "project_name": "Second", "member_count": 0,
         "project_admin_count": 0, "members_per_project_admin": None},
    ]

    response = client.delete(f"/admin-assignments/{assignment}", headers=system)
    assert response.status_code == 204 and response.content == b""
    assert client.delete(f"/admin-assignments/{assignment}", headers=system).status_code == 404
    assert client.get(members_url, headers=project_admin).status_code == 403

    with psycopg.connect(dsn, row_factory=dict_row) as conn:
        assert conn.execute("SELECT full_name FROM employees WHERE employee_id = %s",
                            (employee,)).fetchone()["full_name"] == "renamed employee"
        events = conn.execute(
            "SELECT action, actor_employee_id, changed_at FROM admin_assignment_audit "
            "WHERE employee_id = %s ORDER BY audit_id", (people["project"],),
        ).fetchall()
    assert [event["action"] for event in events] == ["grant", "revoke"]
    assert all(event["actor_employee_id"] == people["system"] for event in events)
    history_url = "/admin-assignments/history"
    assert client.get(history_url, headers=plain).status_code == 403
    grant_at, revoke_at = (event["changed_at"].isoformat() for event in events)
    assert client.get(history_url, headers=system, params={"from": revoke_at, "to": grant_at}).status_code == 422
    response = client.get(history_url, headers=system, params={"from": grant_at, "to": revoke_at})
    assert response.status_code == 200, response.text
    assert [item["action"] for item in response.json()["items"]] == ["grant"]
    assert "total" not in response.json()


async def run_in_test_pool(dsn, action):
    async with asyncpg.create_pool(async_dsn(dsn), min_size=0, max_size=1) as pool:
        return await db.run(pool, action, serializable=True)


def test_retries_a_real_serialization_failure(api):
    _, dsn, people = api
    attempts = []
    person = people["plain"]

    async def transaction(conn):
        attempts.append(await conn.fetchval("SHOW transaction_isolation"))
        await conn.fetchval("SELECT full_name FROM employees WHERE employee_id = $1", person)
        if len(attempts) == 1:
            concurrent = await asyncpg.connect(async_dsn(dsn))
            try:
                await concurrent.execute("UPDATE employees SET full_name = 'Concurrent update' WHERE employee_id = $1", person)
            finally:
                await concurrent.close()
        return await conn.fetchval("SELECT full_name FROM employees WHERE employee_id = $1 FOR UPDATE", person)

    assert asyncio.run(run_in_test_pool(dsn, transaction)) == "Concurrent update"
    assert attempts == ["serializable", "serializable"]


@pytest.mark.parametrize("failures", [2, 3])
def test_serialization_at_commit_has_three_attempts(failures):
    from contextlib import asynccontextmanager

    attempts = []
    calls = []

    class Connection:
        @asynccontextmanager
        async def transaction(self, *, isolation, readonly):
            assert isolation == "serializable" and not readonly
            attempts.append("begin")
            yield
            if len(attempts) <= failures:
                raise asyncpg.SerializationError("commit conflict")

    class Pool:
        @asynccontextmanager
        async def acquire(self, *, timeout):
            yield Connection()

    async def work(conn):
        calls.append("work")
        return "ok"

    if failures == 3:
        with pytest.raises(asyncpg.SerializationError):
            asyncio.run(db.run(Pool(), work, serializable=True))
    else:
        assert asyncio.run(db.run(Pool(), work, serializable=True)) == "ok"

    assert len(attempts) == len(calls) == 3


def test_database_rolls_back_assignment_and_audit(api):
    _, dsn, people = api
    with psycopg.connect(dsn) as conn:
        target = conn.execute(
            "INSERT INTO employees (full_name) VALUES ('Rollback target') RETURNING employee_id",
        ).fetchone()[0]

    async def abort_after_grant(conn):
        await conn.execute("SELECT grant_admin_role($1, $2, 'system_admin', NULL)", people["super"], target)
        raise RuntimeError("abort before commit")

    with pytest.raises(RuntimeError, match="abort before commit"):
        asyncio.run(run_in_test_pool(dsn, abort_after_grant))

    with psycopg.connect(dsn) as conn:
        assert not conn.execute("SELECT 1 FROM admin_assignments WHERE employee_id = %s", (target,)).fetchall()
        assert not conn.execute("SELECT 1 FROM admin_assignment_audit WHERE employee_id = %s", (target,)).fetchall()


def test_admin_grant_is_post_only_and_repeat_conflicts(api, api_headers):
    client, dsn, people = api
    payload = {"employee_id": people["plain"], "admin_role": "system_admin"}
    headers = api_headers("super")
    path = "/admin-assignments"
    operations = client.get("/openapi.json").json()["paths"][path]
    assert "put" not in operations
    assert operations["post"]["operationId"] == "admin_grant"
    assert {"201", "409"} <= operations["post"]["responses"].keys()
    assert "200" not in operations["post"]["responses"]
    assert client.put(path, headers=headers, json=payload).status_code == 405
    first = client.post(path, headers=headers, json=payload)
    assert first.status_code == 201, first.text
    repeated = client.post(path, headers=headers, json=payload)
    assert repeated.status_code == 409 and repeated.json()["code"] == "conflict"
    assert client.post(path, headers=api_headers("system"), json=payload).status_code == 403
    assert client.post(path, headers=headers, json={**payload, "admin_role": "superadmin"}).status_code == 409
    with psycopg.connect(dsn) as conn:
        assert conn.execute(
            "SELECT count(*) FROM admin_assignment_audit WHERE employee_id = %s", (people["plain"],),
        ).fetchone()[0] == 1
