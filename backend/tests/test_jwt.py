import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa

from conftest import sign_token


@pytest.mark.parametrize("changes", [
    {"exp": 1}, {"exp": None}, {"iss": "wrong"}, {"aud": "wrong"}, {"azp": "other"},
    {"typ": "ID"}, {"employee_id": "0"}, {"employee_id": None}, {"employee_id": ["1"]},
    {"employee_id": "9007199254740992"}, {"sub": None},
])
def test_invalid_jwt_does_not_identify_employee(validation_client, jwt_key, changes):
    token = sign_token(1, jwt_key, **changes)
    response = validation_client.get("/projects", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 401
    assert response.json()["code"] == "unauthenticated"
    assert response.headers["WWW-Authenticate"] == "Bearer"


def test_wrong_signing_key(validation_client):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    headers = {"Authorization": f"Bearer {sign_token(1, key)}"}
    assert validation_client.get("/projects", headers=headers).status_code == 401


def test_keycloak_unavailable(validation_client, validation_headers, monkeypatch):
    def offline(self, kid):
        raise jwt.exceptions.PyJWKClientConnectionError("offline")

    monkeypatch.setattr(jwt.PyJWKClient, "get_signing_key", offline)
    assert validation_client.get("/projects", headers=validation_headers).status_code == 503


def test_swagger_login(validation_client):
    schema = validation_client.get("/openapi.json").json()
    flows = schema["components"]["securitySchemes"]["Keycloak"]["flows"]
    assert list(flows) == ["authorizationCode"]
    assert "usePkceWithAuthorizationCodeGrant" in validation_client.get("/docs").text


def test_new_employee_permissions_without_restart(api, api_headers, jwt_key):
    client, _, _ = api
    superadmin = api_headers("super")
    created = client.post("/employees", headers=superadmin, json={"full_name": "Новый сотрудник"})
    assert created.status_code == 201, created.text
    employee_id = created.json()["employee_id"]

    headers = {"Authorization": f"Bearer {sign_token(employee_id, jwt_key)}"}
    assert client.get("/projects", headers=headers).status_code == 403

    granted = client.post("/admin-assignments", headers=superadmin, json={
        "employee_id": employee_id, "admin_role": "system_admin",
    })
    assert granted.status_code == 201, granted.text
    assert client.get("/projects", headers=headers).status_code == 200
