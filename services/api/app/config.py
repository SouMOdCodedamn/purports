"""Settings, read from environment variables (or a local .env file), never written in code."""

from functools import lru_cache
from typing import Literal

from pydantic import AnyHttpUrl, Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="PURPORTS_", env_file=".env", extra="ignore")

    environment: Literal["development", "staging", "production"] = "development"

    # Your Supabase project address, for example https://abcdefgh.supabase.co
    supabase_url: AnyHttpUrl

    # Supabase puts "authenticated" in the aud claim of every signed-in user's token.
    jwt_audience: str = "authenticated"

    # How long to keep Supabase's public signing keys before fetching them again.
    # Supabase caches them for 10 minutes and asks apps not to cache for longer (ADR-0004).
    jwks_cache_seconds: int = Field(default=300, ge=30, le=600)

    # Web addresses allowed to call the API from a browser. Empty means none.
    allowed_origins: list[str] = []

    @property
    def jwt_issuer(self) -> str:
        return f"{str(self.supabase_url).rstrip('/')}/auth/v1"

    @property
    def jwks_url(self) -> str:
        return f"{self.jwt_issuer}/.well-known/jwks.json"


@lru_cache
def get_settings() -> Settings:
    return Settings()  # values come from the environment
