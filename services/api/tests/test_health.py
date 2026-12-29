import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app import __version__
from app.accounts import fingerprint
from app.config import Settings


def test_health_needs_no_sign_in(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "version": __version__}


def test_issuer_and_audience_come_from_the_project_id() -> None:
    settings = Settings(firebase_project_id="purports-app")
    assert settings.token_issuer == "https://securetoken.google.com/purports-app"
    assert settings.token_audience == "purports-app"


def test_a_project_id_that_could_change_the_issuer_address_is_refused() -> None:
    with pytest.raises(ValidationError):
        Settings(firebase_project_id="evil.example/x")


def test_logs_get_a_fingerprint_not_the_user_id() -> None:
    one, other = "aB3dE5fG7hJ9kL1mN3pQ5rS7tU9v", "zY8xW6vU4tS2rQ0pO8nM6lK4jI2h"
    assert len(fingerprint(one)) == 12
    assert fingerprint(one) == fingerprint(one)  # the same user can be followed through the logs
    assert fingerprint(one) != fingerprint(other)
    assert one not in fingerprint(one)
