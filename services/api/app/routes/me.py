"""The signed-in reader's own account: who am I, and delete me.

Play Store and privacy law both require that people can delete their account and data.
"""

import logging
from functools import lru_cache
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Response, status
from pydantic import BaseModel

from app.accounts import AccountEraser, FirebaseAccountEraser, fingerprint
from app.auth import CurrentUser, current_user, recently_signed_in
from app.config import get_settings

log = logging.getLogger(__name__)
router = APIRouter(tags=["account"])


class Me(BaseModel):
    id: str
    email: str | None


@lru_cache
def _eraser_for(project_id: str) -> AccountEraser:
    return FirebaseAccountEraser(project_id)


def get_account_eraser() -> AccountEraser:
    return _eraser_for(get_settings().firebase_project_id)


@router.get("/me")
def me(user: Annotated[CurrentUser, Depends(current_user)]) -> Me:
    return Me(id=user.id, email=user.email)


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
def delete_me(
    user: Annotated[CurrentUser, Depends(recently_signed_in)],
    eraser: Annotated[AccountEraser, Depends(get_account_eraser)],
) -> Response:
    """Deletes everything the reader saved, then their sign-in. Needs a recent sign-in."""
    try:
        eraser.erase(user.id)
    except Exception as exc:
        log.exception("Could not erase account %s", fingerprint(user.id))
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="We couldn't delete your account just now. Please try again in a few minutes.",
        ) from exc
    return Response(status_code=status.HTTP_204_NO_CONTENT)
