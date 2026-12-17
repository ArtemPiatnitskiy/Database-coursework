import os
import re
from datetime import datetime, timedelta, timezone
from typing import Annotated

import jwt
from fastapi import Depends, HTTPException, Request, Security
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

MAX_ID = 9_007_199_254_740_991
JWT_ALGORITHM = "HS256"
JWT_ISSUER = "access-control"
JWT_AUDIENCE = "access-control-api"
JWT_LIFETIME = timedelta(days=180)
bearer = HTTPBearer(scheme_name="bearerAuth", bearerFormat="JWT", auto_error=False)


def load_jwt_key() -> bytes:
    secret = os.environ.get("ACCESS_JWT_SECRET", "")
    if not re.fullmatch(r"[0-9a-fA-F]{64}", secret):
        raise RuntimeError("ACCESS_JWT_SECRET должен содержать 64 шестнадцатеричных символа")
    return bytes.fromhex(secret)


def parse_employee_id(value: str) -> int | None:
    if re.fullmatch(r"[1-9][0-9]{0,15}", value):
        employee_id = int(value)
        if employee_id <= MAX_ID:
            return employee_id
    return None


def sign_token(employee_id: int, key: bytes) -> str:
    return jwt.encode(
        {
            "sub": str(employee_id),
            "iss": JWT_ISSUER,
            "aud": JWT_AUDIENCE,
            "exp": datetime.now(timezone.utc) + JWT_LIFETIME,
        },
        key,
        algorithm=JWT_ALGORITHM,
    )


async def actor_id(
    request: Request,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Security(bearer)],
) -> int:
    if credentials is not None:
        try:
            claims = jwt.decode(
                credentials.credentials,
                request.app.state.jwt_key,
                algorithms=[JWT_ALGORITHM],
                issuer=JWT_ISSUER,
                audience=JWT_AUDIENCE,
                options={"require": ["sub", "iss", "aud", "exp"]},
            )
        except (jwt.InvalidTokenError, TypeError, ValueError, OverflowError):
            pass
        else:
            employee_id = parse_employee_id(claims["sub"])
            if employee_id is not None and type(claims["exp"]) is int:
                return employee_id
    raise HTTPException(401, "Требуется действующий токен", headers={"WWW-Authenticate": "Bearer"})


Actor = Annotated[int, Depends(actor_id)]
