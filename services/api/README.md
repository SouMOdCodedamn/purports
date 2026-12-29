# Purports API

Python FastAPI service for work that shouldn't run on phones: importing books, deleting accounts, sending email, and anything another person will see (ADR-0006).

| Route | Sign-in | Purpose |
| --- | --- | --- |
| `GET /health` | No | Uptime check |
| `GET /api/v1/me` | Yes | Returns the signed-in user's id and email |
| `DELETE /api/v1/me` | Yes, in the last 5 minutes | Erases everything under `users/{uid}`, then the sign-in record |

## Run it

```bash
cd services/api
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
cp .env.example .env          # then set PURPORTS_FIREBASE_PROJECT_ID
uvicorn app.main:app --reload # open http://127.0.0.1:8000/docs
```

## Check it

```bash
ruff check . && ruff format --check . && mypy app && pytest && pip-audit --skip-editable
```

The tests use their own signing key and a fake certificate server in place of Google's, so they run offline.

## How sign-in is checked

See `app/auth.py`. The app sends the user's Firebase ID token. The API accepts it only if, as Firebase's documentation requires:

- the header says RS256, and the key id matches one of Google's published certificates;
- the signature checks out with that key;
- it has not expired, it was issued in the past, and the sign-in (`auth_time`) was in the past;
- the audience is our Firebase project id and the issuer is `https://securetoken.google.com/<project id>`;
- it names a user, whose id we also require to be 1 to 128 letters, digits, `-` or `_`, because it becomes a Firestore path.

Google's certificates are cached for as long as their `Cache-Control: max-age` says. An unknown key id triggers at most one early refresh a minute.

## Deleting an account

`DELETE /api/v1/me` needs a sign-in in the last five minutes, so the app should ask the user to sign in again first. It uses the Admin SDK with Application Default Credentials: on the server, the host's service account; on your computer, `gcloud auth application-default login`. Never use a key file in this repository.
