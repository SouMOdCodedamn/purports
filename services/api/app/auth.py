"""Checks Firebase ID tokens (ADR-0006).

Firebase's documentation lists what a backend must check when it verifies ID tokens itself.
A token is accepted only if:
  * its header says RS256 and names a key id (kid) found in Google's published certificates,
    and its signature checks out with that key;
  * it has not expired (exp), was issued in the past (iat), and records a sign-in in the past
    (auth_time);
  * its audience (aud) is our Firebase project id and its issuer (iss) is
    https://securetoken.google.com/<project id>;
  * it names a user (sub). We also require the user id to be 1 to 128 letters, digits, "-" or
    "_", because it becomes part of a Firestore path (users/{uid}); Firebase's own ids fit.

Any other algorithm (HS256, ES256, "none") is refused before the signature is even looked at.
"""

import logging
import re
import threading
import time
from collections.abc import Callable
from dataclasses import dataclass
from functools import lru_cache
from typing import Annotated, Any, Protocol

import httpx
import jwt
from cryptography import x509
from cryptography.hazmat.primitives.asymmetric.rsa import RSAPublicKey
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.config import get_settings

log = logging.getLogger(__name__)

GOOGLE_CERTIFICATES_URL = (
    "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com"
)
ALGORITHM = "RS256"
CLOCK_LEEWAY_SECONDS = 30
REQUIRED_CLAIMS = ["exp", "iat", "auth_time", "sub", "aud", "iss"]
USER_ID_PATTERN = re.compile(r"[A-Za-z0-9_-]{1,128}")


class PublicKeySource(Protocol):
    """Finds the public key for a key id. GoogleCertificates is one; tests use another."""

    def key_for(self, key_id: str) -> RSAPublicKey | None: ...


class InvalidTokenError(Exception):
    """The token was missing, malformed, expired, or not ours. The reason is logged, never shown."""


@dataclass(frozen=True)
class CurrentUser:
    id: str
    email: str | None
    email_verified: bool
    signed_in_at: int  # auth_time: when the user last entered their credentials (Unix seconds)


class GoogleCertificates:
    """Google's public certificates for Firebase ID tokens, cached as Google's response says.

    Firebase's documentation says to use the max-age in the Cache-Control header to decide when
    to fetch them again. Two safety limits on top of that:
      * an unknown key id triggers an early fetch (Google may have rotated its keys), but at most
        once a minute, so a flood of forged tokens cannot make us hammer Google;
      * if a fetch fails, the keys we already have are kept and the fetch is retried a minute later.
    """

    def __init__(
        self,
        *,
        http: httpx.Client | None = None,
        clock: Callable[[], float] = time.monotonic,
        min_refresh_seconds: float = 60,
        fallback_cache_seconds: float = 300,
        max_cache_seconds: float = 24 * 3600,
    ) -> None:
        self._http = http or httpx.Client(timeout=10.0)
        self._clock = clock
        self._min_refresh = min_refresh_seconds
        self._fallback = fallback_cache_seconds
        self._max = max_cache_seconds
        self._keys: dict[str, RSAPublicKey] = {}
        self._expires_at = float("-inf")
        self._last_fetch = float("-inf")
        self._lock = threading.Lock()  # FastAPI runs plain functions on several threads

    def key_for(self, key_id: str) -> RSAPublicKey | None:
        with self._lock:
            now = self._clock()
            expired = now >= self._expires_at
            unknown = key_id not in self._keys and now - self._last_fetch >= self._min_refresh
            if expired or unknown:
                self._fetch(now)
            return self._keys.get(key_id)

    def _fetch(self, now: float) -> None:
        self._last_fetch = now
        try:
            response = self._http.get(GOOGLE_CERTIFICATES_URL)
            response.raise_for_status()
            body = response.json()
        except (httpx.HTTPError, ValueError) as exc:
            log.warning("Could not fetch Google's token certificates: %s", exc)
            self._expires_at = now + self._min_refresh
            return

        keys = _rsa_keys_from(body)
        if not keys:
            log.warning("Google's token certificates held no usable RSA keys")
            self._expires_at = now + self._min_refresh
            return
        self._keys = keys
        self._expires_at = now + self._cache_seconds(response.headers.get("cache-control"))

    def _cache_seconds(self, cache_control: str | None) -> float:
        match = re.search(r"max-age=(\d+)", cache_control or "")
        if match is None:
            return self._fallback
        return min(max(float(match.group(1)), self._min_refresh), self._max)


def _rsa_keys_from(body: Any) -> dict[str, RSAPublicKey]:
    """Google sends {"key id": "-----BEGIN CERTIFICATE-----..."}; keep the RSA public keys."""
    if not isinstance(body, dict):
        return {}
    keys: dict[str, RSAPublicKey] = {}
    for key_id, pem in body.items():
        if not isinstance(key_id, str) or not isinstance(pem, str):
            continue
        try:
            public_key = x509.load_pem_x509_certificate(pem.encode()).public_key()
        except ValueError:
            continue
        if isinstance(public_key, RSAPublicKey):
            keys[key_id] = public_key
    return keys


class TokenVerifier:
    def __init__(self, *, project_id: str, keys: PublicKeySource) -> None:
        self._audience = project_id
        self._issuer = f"https://securetoken.google.com/{project_id}"
        self._keys = keys

    def verify(self, token: str) -> CurrentUser:
        try:
            header = jwt.get_unverified_header(token)
        except jwt.PyJWTError as exc:
            raise InvalidTokenError("malformed token") from exc
        if header.get("alg") != ALGORITHM:
            raise InvalidTokenError(f"signing algorithm {header.get('alg')!r} is not allowed")
        key_id = header.get("kid")
        if not isinstance(key_id, str) or not key_id:
            raise InvalidTokenError("token names no key id")
        key = self._keys.key_for(key_id)
        if key is None:
            raise InvalidTokenError("token names an unknown key id")

        try:
            claims: dict[str, Any] = jwt.decode(
                token,
                key,
                algorithms=[ALGORITHM],
                audience=self._audience,
                issuer=self._issuer,
                leeway=CLOCK_LEEWAY_SECONDS,
                options={"require": REQUIRED_CLAIMS},
            )
        except jwt.PyJWTError as exc:
            raise InvalidTokenError(str(exc)) from exc

        latest_allowed = time.time() + CLOCK_LEEWAY_SECONDS
        for name in ("iat", "auth_time"):
            value = claims[name]
            if isinstance(value, bool) or not isinstance(value, int) or value > latest_allowed:
                raise InvalidTokenError(f"{name} must be a time in the past")

        user_id = claims["sub"]
        if not isinstance(user_id, str) or USER_ID_PATTERN.fullmatch(user_id) is None:
            raise InvalidTokenError("token's user id is missing or has an unexpected form")

        email = claims.get("email")
        return CurrentUser(
            id=user_id,
            email=email if isinstance(email, str) else None,
            email_verified=claims.get("email_verified") is True,
            signed_in_at=claims["auth_time"],
        )


@lru_cache
def _verifier_for(project_id: str) -> TokenVerifier:
    return TokenVerifier(project_id=project_id, keys=GoogleCertificates())


def get_token_verifier() -> TokenVerifier:
    return _verifier_for(get_settings().firebase_project_id)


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
        log.info("Rejected sign-in token: %s", exc)
        raise unauthorised from exc


def recently_signed_in(user: Annotated[CurrentUser, Depends(current_user)]) -> CurrentUser:
    """For dangerous actions: the user must have entered their credentials in the last few minutes.

    A stolen token, or a phone left unlocked, is then not enough to delete an account.
    Firebase asks the same of its own delete-account call ("requires recent login").
    """
    if time.time() - user.signed_in_at > get_settings().recent_sign_in_seconds:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={
                "code": "recent_sign_in_required",
                "message": "For your safety, please sign in again to confirm.",
            },
        )
    return user
