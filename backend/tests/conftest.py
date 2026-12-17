import os
from pathlib import Path
from secrets import token_bytes
from urllib.parse import quote, urlencode
from uuid import uuid4

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg import conninfo, sql
from psycopg.rows import dict_row

from app.auth import sign_token
from app.main import app

SQL_SRC = Path(__file__).resolve().parents[2] / "database" / "src"


def async_dsn(dsn):
    settings = conninfo.conninfo_to_dict(dsn)
    database = quote(settings.pop("dbname"), safe="")
    options = settings.pop("options")
    settings["search_path"] = options.removeprefix("-csearch_path=")
    return f"postgresql:///{database}?" + urlencode(settings)


@pytest.fixture
def jwt_key(monkeypatch):
    key = token_bytes(32)
    monkeypatch.setenv("ACCESS_JWT_SECRET", key.hex())
    return key


@pytest.fixture
def validation_headers(jwt_key):
    return {"Authorization": f"Bearer {sign_token(1, jwt_key)}"}


@pytest.fixture
def validation_client(monkeypatch, jwt_key):
    monkeypatch.setenv("DATABASE_URL", "postgresql:///unused")
    with TestClient(app) as client:
        yield client


@pytest.fixture(scope="session")
def test_dsn():
    dsn = os.getenv("TEST_DATABASE_URL")
    if not dsn:
        pytest.skip("Set TEST_DATABASE_URL to an empty access_control_http_test_* database")
    database = conninfo.conninfo_to_dict(dsn).get("dbname", "")
    if not database.startswith("access_control_http_test_"):
        pytest.fail("Use a disposable access_control_http_test_* database")
    return dsn


@pytest.fixture
def prepared_db(test_dsn):
    schema = "case_" + uuid4().hex
    schema_name = sql.Identifier(schema)
    # Pin all connections for this test to their own schema so they can really COMMIT.
    dsn = conninfo.make_conninfo(test_dsn, options=f"-csearch_path={schema}")
    with psycopg.connect(test_dsn, autocommit=True) as control:
        control.execute(sql.SQL("CREATE SCHEMA {}").format(schema_name))
        try:
            with psycopg.connect(dsn, autocommit=True, row_factory=dict_row) as conn:
                conn.execute((SQL_SRC / "migrations" / "001_schema.sql").read_text(encoding="utf-8-sig"))
                for directory in ("triggers", "functions", "queries"):
                    for path in sorted((SQL_SRC / directory).glob("*/*.sql")):
                        conn.execute(path.read_text(encoding="utf-8-sig"))
                with conn.transaction():
                    people = {}
                    for token in ("super", "system", "project", "plain"):
                        people[token] = conn.execute(
                            "INSERT INTO employees (full_name) VALUES (%s) RETURNING employee_id", (token,),
                        ).fetchone()["employee_id"]
                    conn.execute("SELECT set_config('app.actor_employee_id', %s, true)", (str(people["super"]),))
                    for token, role in (("super", "superadmin"), ("system", "system_admin")):
                        conn.execute(
                            """
                            INSERT INTO admin_assignments (employee_id, admin_role_id)
                            SELECT %s, admin_role_id FROM admin_roles WHERE code = %s
                            """,
                            (people[token], role),
                        )
            yield dsn, people
        finally:
            control.execute(sql.SQL("DROP SCHEMA {} CASCADE").format(schema_name))


@pytest.fixture
def api(prepared_db, monkeypatch, jwt_key):
    dsn, people = prepared_db
    monkeypatch.setenv("DATABASE_URL", async_dsn(dsn))
    with TestClient(app, raise_server_exceptions=False) as client:
        yield client, dsn, people


@pytest.fixture
def api_headers(prepared_db, jwt_key):
    _, people = prepared_db

    def headers(actor):
        return {"Authorization": f"Bearer {sign_token(people[actor], jwt_key)}"}

    return headers


@pytest.fixture
def project_scope(api, api_headers):
    client, _, people = api
    system = api_headers("system")
    projects = []
    for name in ("Managed by project admin", "Other project"):
        response = client.post("/projects", headers=system, json={"name": name})
        assert response.status_code == 201, response.text
        projects.append(response.json()["project_id"])
    own, foreign = projects
    target = {"employee_id": people["project"]}
    response = client.post(f"/projects/{own}/members", headers=system, json=target)
    assert response.status_code == 201, response.text
    response = client.post("/admin-assignments", headers=system, json={
        **target, "admin_role": "project_admin", "project_id": own,
    })
    assert response.status_code == 201, response.text
    return own, foreign
