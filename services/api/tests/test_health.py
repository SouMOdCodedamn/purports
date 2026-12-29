from fastapi.testclient import TestClient

from app import __version__
from app.config import Settings


def test_health_needs_no_sign_in(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "version": __version__}


def test_issuer_and_key_list_come_from_the_project_address() -> None:
    settings = Settings(supabase_url="https://abcd.supabase.co/")  # type: ignore[arg-type]
    assert settings.jwt_issuer == "https://abcd.supabase.co/auth/v1"
    assert settings.jwks_url == "https://abcd.supabase.co/auth/v1/.well-known/jwks.json"
