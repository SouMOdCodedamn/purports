"""Test set-up: a fake Firebase project with its own signing key, so tests need no network."""

import os
import time
from collections.abc import Callable, Iterator
from typing import Any

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.asymmetric.rsa import RSAPrivateKey, RSAPublicKey
from fastapi.testclient import TestClient

PROJECT_ID = "demo-purports"
os.environ.setdefault("PURPORTS_FIREBASE_PROJECT_ID", PROJECT_ID)

from app.auth import TokenVerifier, get_token_verifier  # noqa: E402  (needs the env var above)
from app.main import create_app  # noqa: E402
from app.routes.me import get_account_eraser  # noqa: E402

ISSUER = f"https://securetoken.google.com/{PROJECT_ID}"
KEY_ID = "test-key-1"
USER_ID = "aB3dE5fG7hJ9kL1mN3pQ5rS7tU9v"  # shaped like a Firebase uid (28 characters)


class StaticKeys:
    """Plays the part of Google's published certificates, with one known key."""

    def __init__(self, keys: dict[str, RSAPublicKey]) -> None:
        self._keys = keys

    def key_for(self, key_id: str) -> RSAPublicKey | None:
        return self._keys.get(key_id)


class RecordingEraser:
    """Stands in for FirebaseAccountEraser: remembers who was erased, or fails on request."""

    def __init__(self) -> None:
        self.erased: list[str] = []
        self.fail = False

    def erase(self, user_id: str) -> None:
        if self.fail:
            raise RuntimeError("Firestore is unavailable")
        self.erased.append(user_id)


@pytest.fixture(scope="session")
def private_key() -> RSAPrivateKey:
    return rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture(scope="session")
def verifier(private_key: RSAPrivateKey) -> TokenVerifier:
    return TokenVerifier(project_id=PROJECT_ID, keys=StaticKeys({KEY_ID: private_key.public_key()}))


@pytest.fixture
def make_token(private_key: RSAPrivateKey) -> Callable[..., str]:
    """Builds a token shaped like a Firebase ID token. Override any claim, or the key id."""

    def _make(kid: str | None = KEY_ID, **overrides: Any) -> str:
        now = int(time.time())
        claims: dict[str, Any] = {
            "iss": ISSUER,
            "aud": PROJECT_ID,
            "sub": USER_ID,
            "user_id": USER_ID,
            "auth_time": now,
            "iat": now,
            "exp": now + 3600,
            "email": "reader@example.test",
            "email_verified": True,
            "firebase": {"sign_in_provider": "google.com", "identities": {}},
        }
        claims.update(overrides)
        claims = {k: v for k, v in claims.items() if v is not None}
        headers = {"kid": kid} if kid is not None else {}
        return jwt.encode(claims, private_key, algorithm="RS256", headers=headers)

    return _make


@pytest.fixture
def eraser() -> RecordingEraser:
    return RecordingEraser()


@pytest.fixture
def client(verifier: TokenVerifier, eraser: RecordingEraser) -> Iterator[TestClient]:
    app = create_app()
    app.dependency_overrides[get_token_verifier] = lambda: verifier
    app.dependency_overrides[get_account_eraser] = lambda: eraser
    with TestClient(app) as test_client:
        yield test_client
