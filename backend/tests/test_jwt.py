from datetime import datetime, timedelta, timezone
from secrets import token_bytes

import jwt
import pytest
from fastapi.testclient import TestClient

from app.issue_token import main as issue_token
from app.main import app


@pytest.mark.parametrize("change", ["wrong-key", "expiry", "no-expiry", "issuer", "audience", "employee-id"])
def test_invalid_jwt_does_not_identify_employee(validation_client, jwt_key, change):
    now = datetime.now(timezone.utc)
    claims = {
        "sub": "1",
        "iss": "access-control",
        "aud": "access-control-api",
        "exp": now + timedelta(minutes=5),
    }
    key = jwt_key
    if change == "wrong-key":
        key = token_bytes(32)
    elif change == "expiry":
        claims["exp"] = now - timedelta(seconds=1)
    elif change == "no-expiry":
        del claims["exp"]
    elif change == "issuer":
        claims["iss"] = "other-issuer"
    elif change == "audience":
        claims["aud"] = "other-api"
    elif change == "employee-id":
        claims["sub"] = "0"

    token = jwt.encode(claims, key, algorithm="HS256")
    response = validation_client.get("/projects", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 401
    assert response.json()["code"] == "unauthenticated"
    assert response.headers["WWW-Authenticate"] == "Bearer"


@pytest.mark.parametrize("secret", [None, "invalid"])
def test_startup_requires_jwt_key(monkeypatch, secret):
    monkeypatch.setenv("DATABASE_URL", "unused")
    if secret is None:
        monkeypatch.delenv("ACCESS_JWT_SECRET", raising=False)
    else:
        monkeypatch.setenv("ACCESS_JWT_SECRET", secret)
    with pytest.raises(RuntimeError, match="ACCESS_JWT_SECRET"):
        with TestClient(app):
            pytest.fail("Приложение запустилось без корректного ключа JWT")


def test_new_employee_uses_issued_token_without_restart(api, api_headers, capsys):
    client, _, _ = api
    superadmin = api_headers("super")
    created = client.post("/employees", headers=superadmin, json={"full_name": "Новый сотрудник"})
    assert created.status_code == 201, created.text
    employee_id = created.json()["employee_id"]

    issue_token([str(employee_id)])
    headers = {"Authorization": f"Bearer {capsys.readouterr().out.strip()}"}
    assert client.get("/projects", headers=headers).status_code == 403

    granted = client.post("/admin-assignments", headers=superadmin, json={
        "employee_id": employee_id, "admin_role": "system_admin",
    })
    assert granted.status_code == 201, granted.text
    assert client.get("/projects", headers=headers).status_code == 200


def test_operator_cannot_issue_token_for_missing_employee(api, capsys):
    with pytest.raises(SystemExit) as failure:
        issue_token(["9999"])
    assert failure.value.code != 0
    output = capsys.readouterr()
    assert output.out == ""
    assert "Сотрудник не найден" in output.err
