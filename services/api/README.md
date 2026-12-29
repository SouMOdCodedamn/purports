# Purports API

Python FastAPI service for work that shouldn't run on phones: importing books, sending email, and anything another person will see (ADR-0002). Module 1 contains the skeleton: settings, sign-in checks and two routes.

| Route | Sign-in | Purpose |
| --- | --- | --- |
| `GET /health` | No | Uptime check |
| `GET /api/v1/me` | Yes | Returns the signed-in user's id and email |

## Run it

```bash
cd services/api
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
cp .env.example .env          # then set PURPORTS_SUPABASE_URL
uvicorn app.main:app --reload # open http://127.0.0.1:8000/docs
```

## Check it

```bash
ruff check . && ruff format --check . && mypy app && pytest
```

The tests use their own signing key in place of Supabase's, so they run offline.

## How sign-in is checked

See `app/auth.py` and `docs/adr/0004-verify-tokens-with-signing-keys.md`. In short: the token must be signed with one of your project's public signing keys (ES256 or RS256), come from your project, be meant for signed-in users, and not be expired. Old shared-secret tokens (HS256) are refused.

Your Supabase project must use **JWT signing keys** (asymmetric), not the legacy JWT secret. Set this in the Supabase dashboard under the JWT signing keys settings before connecting the app.
