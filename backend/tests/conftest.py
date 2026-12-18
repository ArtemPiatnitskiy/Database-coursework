import os
from pathlib import Path
from time import time
from types import SimpleNamespace
from urllib.parse import quote, urlencode
from uuid import uuid4

import jwt
import psycopg
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient
from psycopg import conninfo, sql
from psycopg.rows import dict_row

from app.core.auth import AUDIENCE, CLIENT_ID, ISSUER
from main import app

SQL_SRC = Path(__file__).resolve().parents[2] / "database" / "src"
ROLE_SQL = tuple(
    line.split()[1] for line in (SQL_SRC / "role_requests/install.psql").read_text().splitlines()
    if line.startswith("\\ir ")
)


def async_dsn(dsn):
    settings = conninfo.conninfo_to_dict(dsn)
    database = quote(settings.pop("dbname"), safe="")
    options = settings.pop("options")
    settings["search_path"] = options.removeprefix("-csearch_path=")
    return f"postgresql:///{database}?" + urlencode(settings)


@pytest.fixture(scope="session")
def signing_key():
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture
def jwt_key(monkeypatch, signing_key):
    public = SimpleNamespace(key=signing_key.public_key())
    monkeypatch.setattr(jwt.PyJWKClient, "get_signing_key", lambda self, kid: public)
    return signing_key


def sign_token(employee_id, key, /, **overrides):
    now = int(time())
    claims = {
        "sub": "test-subject", "employee_id": str(employee_id), "typ": "Bearer", "azp": CLIENT_ID,
        "iss": ISSUER, "aud": AUDIENCE, "iat": now, "exp": now + 300,
    }
    claims.update(overrides)
    return jwt.encode({k: v for k, v in claims.items() if v is not None}, key,
                      algorithm="RS256", headers={"kid": "test"})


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
                for filename in (
                    "migrations/schema.sql",
                    "data/reference.sql",
                    "administration/views/members/v_project_members_display.sql",
                    "administration/views/admins/v_admin_assignments_display.sql",
                    "administration/indexes/members.sql",
                    "document_access/indexes/documents.sql",
                ):
                    conn.execute((SQL_SRC / filename).read_text(encoding="utf-8-sig"))
                for directory in ("triggers", "functions", "procedures", "queries"):
                    for path in sorted((SQL_SRC / "administration" / directory).glob("*/*.sql")):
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


@pytest.fixture
def role_catalog(api, project_scope, api_headers):
    client, dsn, people = api
    own, foreign = project_scope
    admin = api_headers("project")
    with psycopg.connect(dsn) as conn:
        for path in ("document_access/views/view1.sql", "document_access/views/view2.sql", "document_access/functions/01_access_functions.sql",
                     "document_access/triggers/02_validation_trigger.sql",
                     "document_access/triggers/03_audit.sql", "document_access/procedures/04_change_role_permission.sql"):
            conn.execute((SQL_SRC / path).read_text(encoding="utf-8-sig"))
        operations = dict(conn.execute("SELECT name, operation_id FROM operations").fetchall())
    permissions = {}
    for project_id, headers in ((own, admin), (foreign, api_headers("system"))):
        response = client.post(f"/projects/{project_id}/documents", headers=headers, json={"name": "План"})
        assert response.status_code == 201, response.text
        document_id = response.json()["document_id"]
        for name, operation_id in operations.items():
            response = client.post(f"/projects/{project_id}/permissions", headers=headers, json={
                "document_id": document_id, "operation_id": operation_id,
            })
            assert response.status_code == 201, response.text
            permissions[project_id, name] = response.json()
    return client, dsn, people["project"], own, foreign, admin, permissions
