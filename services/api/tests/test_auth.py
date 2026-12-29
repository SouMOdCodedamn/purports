"""What /api/v1/me accepts and refuses. Each refusal is an attack or a mistake to guard against."""

import time
from collections.abc import Callable

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi.testclient import TestClient

from tests.conftest import ISSUER, KEY_ID, PROJECT_ID, USER_ID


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
    token = make_token(iat=an_hour_ago - 60, auth_time=an_hour_ago - 60, exp=an_hour_ago)
    assert get_me(client, token) == 401


IN_AN_HOUR = int(time.time()) + 3600


@pytest.mark.parametrize(
    "claims",
    [
        {"aud": "another-project"},  # meant for another Firebase project
        {"iss": "https://securetoken.google.com/another-project"},  # issued for another project
        {"iss": f"https://evil.example/{PROJECT_ID}"},  # not Google's token service
        {"sub": None},  # no user id
        {"sub": ""},  # empty user id
        {"sub": "a" * 129},  # longer than Firebase allows
        {"sub": "../reader-b"},  # would change a Firestore path
        {"exp": None},  # never expires
        {"auth_time": None},  # no record of when the user signed in
        {"auth_time": IN_AN_HOUR},  # a sign-in in the future
        {"iat": IN_AN_HOUR, "exp": IN_AN_HOUR + 3600},  # issued in the future
        {"auth_time": "yesterday"},  # not a time at all
    ],
    ids=[
        "wrong-audience",
        "wrong-issuer",
        "issuer-not-google",
        "no-user-id",
        "empty-user-id",
        "user-id-too-long",
        "user-id-with-path",
        "no-expiry",
        "no-sign-in-time",
        "sign-in-in-future",
        "issued-in-future",
        "sign-in-time-not-a-number",
    ],
)
def test_tokens_with_wrong_claims_are_refused(
    client: TestClient, make_token: Callable[..., str], claims: dict[str, object]
) -> None:
    assert get_me(client, make_token(**claims)) == 401


def test_a_token_signed_with_an_unknown_key_is_refused(
    client: TestClient, make_token: Callable[..., str]
) -> None:
    assert get_me(client, make_token(kid="someone-elses-key")) == 401


def test_a_token_naming_no_key_is_refused(
    client: TestClient, make_token: Callable[..., str]
) -> None:
    assert get_me(client, make_token(kid=None)) == 401


def _firebase_claims() -> dict[str, object]:
    now = int(time.time())
    return {
        "iss": ISSUER,
        "aud": PROJECT_ID,
        "sub": USER_ID,
        "auth_time": now,
        "iat": now,
        "exp": now + 3600,
    }


def test_a_shared_secret_token_is_refused(client: TestClient) -> None:
    # HS256 would let anyone who learns the secret mint tokens. Firebase never uses it.
    token = jwt.encode(
        _firebase_claims(),
        "a-guessable-secret-that-is-long-enough",
        algorithm="HS256",
        headers={"kid": KEY_ID},
    )
    assert get_me(client, token) == 401


def test_an_unsigned_token_is_refused(client: TestClient) -> None:
    # The Firebase Auth emulator issues unsigned tokens; the API must never accept them.
    token = jwt.encode(_firebase_claims(), key=None, algorithm="none", headers={"kid": KEY_ID})
    assert get_me(client, token) == 401


def test_a_token_signed_with_another_algorithm_is_refused(client: TestClient) -> None:
    other_key = ec.generate_private_key(ec.SECP256R1())
    token = jwt.encode(_firebase_claims(), other_key, algorithm="ES256", headers={"kid": KEY_ID})
    assert get_me(client, token) == 401
