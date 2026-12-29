"""DELETE /api/v1/me: deleting an account needs a fresh sign-in, and erases only the caller."""

import time
from collections.abc import Callable

from fastapi.testclient import TestClient

from tests.conftest import USER_ID, RecordingEraser


def delete_me(client: TestClient, token: str | None) -> int:
    headers = {"Authorization": f"Bearer {token}"} if token is not None else {}
    return client.delete("/api/v1/me", headers=headers).status_code


def test_a_recent_sign_in_can_delete_the_account(
    client: TestClient, make_token: Callable[..., str], eraser: RecordingEraser
) -> None:
    assert delete_me(client, make_token()) == 204
    assert eraser.erased == [USER_ID]


def test_an_old_sign_in_must_sign_in_again_first(
    client: TestClient, make_token: Callable[..., str], eraser: RecordingEraser
) -> None:
    # The token itself is fresh (refreshed an hour later), but the password was typed long ago.
    ten_minutes_ago = int(time.time()) - 600
    response = client.delete(
        "/api/v1/me", headers={"Authorization": f"Bearer {make_token(auth_time=ten_minutes_ago)}"}
    )
    assert response.status_code == 403
    assert response.json()["detail"]["code"] == "recent_sign_in_required"
    assert eraser.erased == []


def test_without_a_token_nothing_is_deleted(client: TestClient, eraser: RecordingEraser) -> None:
    assert delete_me(client, None) == 401
    assert eraser.erased == []


def test_a_failure_says_try_again_and_leaks_nothing(
    client: TestClient, make_token: Callable[..., str], eraser: RecordingEraser
) -> None:
    eraser.fail = True
    response = client.delete("/api/v1/me", headers={"Authorization": f"Bearer {make_token()}"})
    assert response.status_code == 503
    assert "Firestore" not in response.text  # the internal reason stays in the server log
