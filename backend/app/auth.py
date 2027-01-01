"""Verifies Supabase access tokens."""
import os
from functools import lru_cache
from uuid import UUID

import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

bearer = HTTPBearer(auto_error=False)


@lru_cache
def _jwks(url: str) -> jwt.PyJWKClient:
    return jwt.PyJWKClient(f"{url}/auth/v1/.well-known/jwks.json", cache_keys=True)


def current_user(
    cred: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> UUID:
    if cred is None:
        raise HTTPException(401, "Sign in required")
    secret = os.environ.get("SUPABASE_JWT_SECRET")
    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    if not secret and not url:
        raise HTTPException(503, "Authentication is not configured on the server")
    try:
        if jwt.get_unverified_header(cred.credentials).get("alg") == "HS256":
            if not secret:
                raise jwt.InvalidTokenError("HS256 not accepted")
            key, algorithms = secret, ["HS256"]
        else:
            if not url:
                raise jwt.InvalidTokenError("no JWKS configured")
            key = _jwks(url).get_signing_key_from_jwt(cred.credentials).key
            algorithms = ["ES256", "RS256"]
        claims = jwt.decode(
            cred.credentials,
            key,
            algorithms=algorithms,
            audience="authenticated",
            options={"require": ["exp", "sub", "aud"]},
        )
        return UUID(claims["sub"])
    except jwt.PyJWKClientConnectionError:
        raise HTTPException(503, "Authentication service unreachable")
    except (jwt.PyJWTError, ValueError):
        raise HTTPException(401, "Invalid or expired session")
