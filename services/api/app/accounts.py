"""Erasing an account: everything under users/{uid} in Firestore, then the sign-in record.

Firestore has no cascading deletes (ADR-0006), so this is the API's job. The order matters:
data first, sign-in record last. If anything fails part-way, the user can still sign in and
try again, and running it twice is harmless.

The Admin SDK is loaded only when an account is actually erased, so the API starts, and its
tests run, without Google credentials. On the server it uses Application Default Credentials:
a service account given by the host, never a key file in this repository.
"""

import contextlib
import hashlib
import logging
import threading
from typing import Any, Protocol

from app.auth import USER_ID_PATTERN

log = logging.getLogger(__name__)


class AccountEraser(Protocol):
    def erase(self, user_id: str) -> None: ...


def fingerprint(user_id: str) -> str:
    """A short stand-in for a user id in logs, so logs don't collect identifiers."""
    return hashlib.sha256(user_id.encode()).hexdigest()[:12]


class FirebaseAccountEraser:
    def __init__(self, project_id: str) -> None:
        self._project_id = project_id
        self._app: Any = None
        self._lock = threading.Lock()

    def _firebase_app(self) -> Any:
        with self._lock:
            if self._app is None:
                import firebase_admin  # loaded on first use, on purpose

                self._app = firebase_admin.initialize_app(
                    options={"projectId": self._project_id}, name="purports-account-eraser"
                )
            return self._app

    def erase(self, user_id: str) -> None:
        # Checked again here, so no caller can ever turn a user id into a different path.
        if USER_ID_PATTERN.fullmatch(user_id) is None:
            raise ValueError("unexpected user id")

        from firebase_admin import auth, firestore

        app = self._firebase_app()
        db = firestore.client(app)
        deleted = db.recursive_delete(db.collection("users").document(user_id))
        with contextlib.suppress(auth.UserNotFoundError):  # already gone, from an earlier try
            auth.delete_user(user_id, app=app)
        log.info("Erased account %s (%d documents)", fingerprint(user_id), deleted)
