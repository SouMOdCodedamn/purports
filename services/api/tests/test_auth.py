"""What /api/v1/me accepts and refuses. Each refusal is an attack or mistake to guard against."""

import time
from collections.abc import Callable

import jwt
import pytest
from fastapi.testclient import TestClient

from tests.conftest import ISSUER, USER_ID


def get_me(client: TestClient, token: str | None) -> int:
    headers = {"Authorization": f"Bearer {token}"} if token is not None else {}
    return client.get("/api/v1/me", headers=headers).status_code


def test_a_valid_token_identifies_the_user(
    client: TestClient, make_token: Callable[..., str]
) -> None:
    response = client.get("/api/v1/me", headers={"Authorization": f"Bearer {make_token()}"})
    assert response.status_code == 200
    assert response.json() == {"id": USER_ID, "email": "reader@example.test"}


def test_no_token_is_refused(client: TestClient) -> None:
    response = client.get("/api/v1/me")
    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"


def test_rubbish_is_refused(client: TestClient) -> None:
    assert get_me(client, "not-a-token") == 401


def test_an_expired_token_is_refused(client: TestClient, make_token: Callable[..., str]) -> None:
    an_hour_ago = int(time.time()) - 3600
    assert get_me(client, make_token(iat=an_hour_ago - 60, exp=an_hour_ago)) == 401


@pytest.mark.parametrize(
    "claims",
    [
        {"aud": "anon"},  # meant for something else
        {"iss": "https://another-project.supabase.co/auth/v1"},  # another Supabase project
        {"role": "anon"},  # not a signed-in user
        {"sub": None},  # no user id
        {"exp": None},  # never expires
    ],
    ids=["wrong-audience", "wrong-issuer", "not-signed-in", "no-user-id", "no-expiry"],
)
def test_tokens_with_wrong_claims_are_refused(
    client: TestClient, make_token: Callable[..., str], claims: dict[str, object]
) -> None:
    assert get_me(client, make_token(**claims)) == 401


def test_a_token_signed_with_an_unknown_key_is_refused(
    client: TestClient, make_token: Callable[..., str]
) -> None:
    assert get_me(client, make_token(kid="someone-elses-key")) == 401


def test_a_shared_secret_token_is_refused(client: TestClient) -> None:
    # Old-style HS256 tokens are never accepted, even with correct claims (ADR-0004).
    now = int(time.time())
    claims = {
        "iss": ISSUER,
        "aud": "authenticated",
        "sub": USER_ID,
        "role": "authenticated",
        "iat": now,
        "exp": now + 3600,
    }
    token = jwt.encode(claims, "a-guessable-secret-that-is-long-enough", algorithm="HS256")
    assert get_me(client, token) == 401


def test_an_unsigned_token_is_refused(client: TestClient) -> None:
    now = int(time.time())
    claims = {
        "iss": ISSUER,
        "aud": "authenticated",
        "sub": USER_ID,
        "role": "authenticated",
        "iat": now,
        "exp": now + 3600,
    }
    token = jwt.encode(claims, key=None, algorithm="none")
    assert get_me(client, token) == 401
