"""Test set-up: a fake Supabase project with its own signing key, so tests need no network."""

import os
import time
from collections.abc import Callable, Iterator
from typing import Any

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi.testclient import TestClient

os.environ.setdefault("PURPORTS_SUPABASE_URL", "https://test-project.supabase.co")

from app.auth import TokenVerifier, get_token_verifier  # noqa: E402  (needs the env var above)
from app.main import create_app  # noqa: E402

ISSUER = "https://test-project.supabase.co/auth/v1"
KEY_ID = "test-key-1"
USER_ID = "11111111-1111-1111-1111-111111111111"


class StaticKeys:
    """Plays the part of Supabase's public key list (JWKS) with one known key."""

    def __init__(self, public_jwk: dict[str, Any]) -> None:
        self._jwk = public_jwk

    def get_signing_key_from_jwt(self, token: str) -> jwt.PyJWK:
        if jwt.get_unverified_header(token).get("kid") != self._jwk["kid"]:
            raise jwt.PyJWKClientError("Unable to find a signing key that matches the token")
        return jwt.PyJWK(self._jwk)


@pytest.fixture(scope="session")
def private_key() -> ec.EllipticCurvePrivateKey:
    return ec.generate_private_key(ec.SECP256R1())


@pytest.fixture(scope="session")
def verifier(private_key: ec.EllipticCurvePrivateKey) -> TokenVerifier:
    jwk = jwt.algorithms.ECAlgorithm.to_jwk(private_key.public_key(), as_dict=True)
    jwk.update({"kid": KEY_ID, "alg": "ES256", "use": "sig"})
    return TokenVerifier(issuer=ISSUER, audience="authenticated", keys=StaticKeys(jwk))


@pytest.fixture
def make_token(private_key: ec.EllipticCurvePrivateKey) -> Callable[..., str]:
    """Builds a token like Supabase's. Override any claim, or the key id."""

    def _make(kid: str = KEY_ID, **overrides: Any) -> str:
        now = int(time.time())
        claims: dict[str, Any] = {
            "iss": ISSUER,
            "aud": "authenticated",
            "sub": USER_ID,
            "role": "authenticated",
            "email": "reader@example.test",
            "iat": now,
            "exp": now + 3600,
        }
        claims.update(overrides)
        claims = {k: v for k, v in claims.items() if v is not None}
        return jwt.encode(claims, private_key, algorithm="ES256", headers={"kid": kid})

    return _make


@pytest.fixture
def client(verifier: TokenVerifier) -> Iterator[TestClient]:
    app = create_app()
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    with TestClient(app) as test_client:
        yield test_client
