"""Checks Supabase access tokens (ADR-0004).

A token is accepted only if:
  * it is signed with one of the project's asymmetric signing keys (ES256 or RS256),
    found in Supabase's public key list (JWKS) by the key id in the token header;
  * its issuer is this project and its audience is "authenticated";
  * it has not expired, and it carries a user id (sub).

Tokens signed with the old shared secret (HS256) are refused: Supabase recommends against
checking those in your own code, and asymmetric keys mean this service needs no secret.
"""

import logging
from dataclasses import dataclass
from functools import lru_cache
from typing import Annotated, Any, Protocol

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.config import get_settings

log = logging.getLogger(__name__)

ALLOWED_ALGORITHMS = ("ES256", "RS256")
CLOCK_LEEWAY_SECONDS = 30
REQUIRED_CLAIMS = ["exp", "iat", "sub", "aud", "iss"]


class SigningKeySource(Protocol):
    """Anything that can find the public key for a token. PyJWKClient is one; tests use another."""

    def get_signing_key_from_jwt(self, token: str) -> jwt.PyJWK: ...


class InvalidTokenError(Exception):
    """The token was missing, malformed, expired, or not ours. The reason is logged, never shown."""


@dataclass(frozen=True)
class CurrentUser:
    id: str
    email: str | None


class TokenVerifier:
    def __init__(self, *, issuer: str, audience: str, keys: SigningKeySource) -> None:
        self._issuer = issuer
        self._audience = audience
        self._keys = keys

    def verify(self, token: str) -> CurrentUser:
        try:
            algorithm = jwt.get_unverified_header(token).get("alg")
        except jwt.PyJWTError as exc:
            raise InvalidTokenError("malformed token") from exc
        if algorithm not in ALLOWED_ALGORITHMS:
            raise InvalidTokenError(f"signing algorithm {algorithm!r} is not allowed")

        try:
            signing_key = self._keys.get_signing_key_from_jwt(token)
            claims: dict[str, Any] = jwt.decode(
                token,
                signing_key.key,
                algorithms=list(ALLOWED_ALGORITHMS),
                audience=self._audience,
                issuer=self._issuer,
                leeway=CLOCK_LEEWAY_SECONDS,
                options={"require": REQUIRED_CLAIMS},
            )
        except jwt.PyJWTError as exc:
            raise InvalidTokenError(str(exc)) from exc

        if claims.get("role") != "authenticated":
            raise InvalidTokenError("token is not for a signed-in user")
        email = claims.get("email")
        return CurrentUser(id=str(claims["sub"]), email=email if isinstance(email, str) else None)


@lru_cache
def _verifier_for(issuer: str, audience: str, jwks_url: str, cache_seconds: int) -> TokenVerifier:
    keys = jwt.PyJWKClient(jwks_url, cache_jwk_set=True, lifespan=cache_seconds, timeout=10)
    return TokenVerifier(issuer=issuer, audience=audience, keys=keys)


def get_token_verifier() -> TokenVerifier:
    settings = get_settings()
    return _verifier_for(
        settings.jwt_issuer, settings.jwt_audience, settings.jwks_url, settings.jwks_cache_seconds
    )


_bearer = HTTPBearer(auto_error=False)


def current_user(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    verifier: Annotated[TokenVerifier, Depends(get_token_verifier)],
) -> CurrentUser:
    """FastAPI dependency: add `user: CurrentUser = Depends(current_user)` to protect a route."""
    unauthorised = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Please sign in again.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    if credentials is None:
        raise unauthorised
    try:
        return verifier.verify(credentials.credentials)
    except InvalidTokenError as exc:
        log.info("Rejected access token: %s", exc)
        raise unauthorised from exc
