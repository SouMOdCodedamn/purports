"""Settings, read from environment variables (or a local .env file), never written in code."""

from functools import lru_cache
from typing import Literal

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="PURPORTS_", env_file=".env", extra="ignore")

    environment: Literal["development", "staging", "production"] = "development"

    # Your Firebase project id, from the Firebase console (Project settings). It is not a secret:
    # it appears in the app and in every sign-in token. Google's project id rules: 6 to 30
    # lowercase letters, digits and hyphens, starting with a letter, not ending with a hyphen.
    firebase_project_id: str = Field(pattern=r"^[a-z][a-z0-9-]{4,28}[a-z0-9]$")

    # Dangerous actions (deleting the account) need a sign-in this recent, in seconds.
    recent_sign_in_seconds: int = Field(default=300, ge=60, le=3600)

    # Web addresses allowed to call the API from a browser. Empty means none.
    allowed_origins: list[str] = []

    @property
    def token_issuer(self) -> str:
        return f"https://securetoken.google.com/{self.firebase_project_id}"

    @property
    def token_audience(self) -> str:
        return self.firebase_project_id


@lru_cache
def get_settings() -> Settings:
    return Settings()  # values come from the environment
