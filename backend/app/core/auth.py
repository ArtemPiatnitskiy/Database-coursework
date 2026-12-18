import os
import re
from typing import Annotated

import jwt
from fastapi import Depends, HTTPException, Request, Security
from fastapi.security import OAuth2AuthorizationCodeBearer
from jwt.exceptions import PyJWKClientConnectionError

MAX_ID = 9_007_199_254_740_991
ISSUER = os.getenv("KEYCLOAK_ISSUER", "http://127.0.0.1:8080/realms/access-control")
OIDC = f"{ISSUER}/protocol/openid-connect"
JWKS_URL = os.getenv("KEYCLOAK_JWKS_URL", f"{OIDC}/certs")
AUDIENCE = "access-control-api"
CLIENT_ID = "swagger"
oauth = OAuth2AuthorizationCodeBearer(
    scheme_name="Keycloak",
    authorizationUrl=f"{OIDC}/auth",
    tokenUrl=f"{OIDC}/token",
    scopes={"openid": "OpenID Connect"},
    auto_error=False,
)


def actor_id(request: Request, token: Annotated[str | None, Security(oauth)]) -> int:
    unauthorized = HTTPException(401, "Требуется действующий токен", headers={"WWW-Authenticate": "Bearer"})
    if not token:
        raise unauthorized
    try:
        header = jwt.get_unverified_header(token)
        if header.get("alg") != "RS256" or not header.get("kid"):
            raise unauthorized
        key = request.app.state.jwks.get_signing_key(header["kid"])
        claims = jwt.decode(
            token, key.key, algorithms=["RS256"], issuer=ISSUER, audience=AUDIENCE,
            options={"require": ["sub", "exp", "iat", "employee_id"]},
        )
    except PyJWKClientConnectionError as exc:
        raise HTTPException(503, "Сервис входа временно недоступен") from exc
    except (jwt.PyJWTError, TypeError, ValueError, OverflowError) as exc:
        raise unauthorized from exc

    if claims.get("typ") != "Bearer" or claims.get("azp") != CLIENT_ID:
        raise unauthorized
    value = claims["employee_id"]
    if not isinstance(value, str) or not re.fullmatch(r"[1-9][0-9]{0,15}", value):
        raise unauthorized
    if int(value) > MAX_ID:
        raise unauthorized
    return int(value)


Actor = Annotated[int, Depends(actor_id)]
