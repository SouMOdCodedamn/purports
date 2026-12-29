"""Creates the FastAPI app. Run locally with: uvicorn app.main:app --reload"""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app import __version__
from app.config import get_settings
from app.routes import health, me


def create_app() -> FastAPI:
    settings = get_settings()
    in_production = settings.environment == "production"
    app = FastAPI(
        title="Purports API",
        version=__version__,
        # The interactive docs are handy while building, but not published in production.
        docs_url=None if in_production else "/docs",
        redoc_url=None,
        openapi_url=None if in_production else "/openapi.json",
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.allowed_origins,
        allow_methods=["GET", "POST", "PATCH", "DELETE"],
        allow_headers=["Authorization", "Content-Type"],
    )
    app.include_router(health.router)
    app.include_router(me.router, prefix="/api/v1")
    return app


app = create_app()
