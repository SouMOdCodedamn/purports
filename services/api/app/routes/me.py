"""Who am I? The smallest protected route, used to prove sign-in works from the app."""

from typing import Annotated

from fastapi import APIRouter, Depends
from pydantic import BaseModel

from app.auth import CurrentUser, current_user

router = APIRouter(tags=["account"])


class Me(BaseModel):
    id: str
    email: str | None


@router.get("/me")
def me(user: Annotated[CurrentUser, Depends(current_user)]) -> Me:
    return Me(id=user.id, email=user.email)
