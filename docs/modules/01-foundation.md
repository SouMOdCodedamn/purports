# Module 1 — Foundation

Status: built and tested on 29 Dec 2026 (50 database tests, 14 API tests). **Superseded by [module 2](02-firebase-foundation.md)**: the backend moved to Firebase (ADR-0006). The files below are in the history of the `module-1-foundation` branch; the ideas about row level security, ownership and testing refusals still apply.

This module gives the rest of the project something safe to stand on: the database tables for release 1, the security rules that guard them, an API that can recognise a signed-in user, and CI that checks all of it on every pull request. There is no screen yet. That's deliberate: every later module depends on these rules being right.

## What's in it

| Part | Files | What it does |
| --- | --- | --- |
| Catalogue tables | `supabase/migrations/20261229100000_catalogue.sql` | Shelves, books, editions, chapters, passages, blocks, cross-references |
| Reader data tables | `supabase/migrations/20261229100100_reader_data.sql` | Profiles, settings, reading position, bookmarks, highlights, notes, collections |
| Security rules | `supabase/migrations/20261229100200_security.sql` | Roles, permission checks, row level security on every table |
| Catalogue seed | `supabase/seed.sql` | 6 shelves and 35 book titles (no book text) |
| Database tests | `supabase/tests/database/*.test.sql` | 50 pgTAP checks of who can see and change what |
| API | `services/api/` | FastAPI app, sign-in checking, `/health` and `/api/v1/me` |
| CI | `.github/workflows/` | Runs database and API checks on every pull request |
| Decisions | `docs/adr/0001`–`0005` | Why things are built this way |

## Ideas to understand

Read the files next to each idea. If you can explain each one to a friend, you own this module.

1. **Migrations.** The database is built by running numbered SQL files in order. You never edit a migration after it has run anywhere; you add a new one. That's how every copy of the database (your laptop, CI, staging, production) ends up identical. *See: `supabase/migrations/`.*

2. **Row level security (RLS).** Postgres checks a rule for every row a query touches. `using (user_id = (select auth.uid()))` means "only rows that belong to the person asking". Supabase passes the signed-in user's id to Postgres with each request, and `auth.uid()` reads it. With RLS on, a table with no matching rule returns nothing. *See: `20261229100200_security.sql`.* (The `(select auth.uid())` form is evaluated once per query instead of once per row.)

3. **Defence in depth.** RLS is the main guard, but we also revoke table rights from visitors who aren't signed in, and composite foreign keys such as `(highlight_id, user_id)` make it impossible to attach a note to someone else's highlight, even if a policy were written wrongly. Test 003 proves both. *See: `20261229100100_reader_data.sql`.*

4. **Security definer functions and `search_path`.** `private.can_read_edition()` runs with its owner's rights so it can read `app_roles`, which readers can't. Such functions must pin `search_path = ''` and name every table in full, or someone could trick them into using a look-alike table. They live in the `private` schema so the API can't expose them. Test 001 checks this for every future function too.

5. **Sync without duplicates or lost edits.** Phones create row ids themselves (UUIDs), so retrying an upload can't make a copy. Deletions set `deleted_at` so other devices hear about them. For reading position, a trigger keeps the newest one even if an older one arrives late. *See: `keep_newest_reading_position()` and test 005.*

6. **Checking a sign-in token.** A JWT is a signed note saying "this is user X until time T". The API checks the signature with Supabase's public key, then checks who issued it, who it's for, and that it hasn't expired. It refuses tokens signed with the old shared secret, and unsigned ones. *See: `services/api/app/auth.py`, ADR-0004.*

7. **Dependency injection.** `current_user` asks FastAPI for a `TokenVerifier` instead of building one. In production that verifier fetches Supabase's real keys; in tests we swap in one with a test key (`app.dependency_overrides`). That's why the tests run offline and fast. *See: `services/api/tests/conftest.py`.*

8. **Tests as the specification.** Each test name is a sentence about the product: "Another reader cannot see the highlights." When a test fails, its name tells you which promise broke. We also broke two rules on purpose and confirmed the tests failed. A test that can't fail proves nothing.

## Run it yourself

**Database tests** (Ubuntu or Windows WSL):

```bash
sudo apt-get install -y postgresql-16 postgresql-16-pgtap libtap-parser-sourcehandler-pgtap-perl
sudo systemctl start postgresql
sudo -u postgres createuser --superuser "$USER"
scripts/db/test-local.sh
```

On a Mac: `brew install postgresql@16 pgtap`, start Postgres, then run the same script. (`pg_prove` comes with Perl's `TAP::Parser::SourceHandler::pgTAP`.)

You should see `Files=5, Tests=50 … Result: PASS`.

**API:**

```bash
cd services/api
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
ruff check . && ruff format --check . && mypy app && pytest
```

You should see `14 passed`.

## Exercises

Do these yourself, without AI-written code. Each one has a test that tells you when you're right.

1. **Prove notes are private from visitors who aren't signed in.** Add a check to `003-reader-data-privacy.test.sql` that `select count(*) from public.notes` throws `42501` for the `anon` role. Remember to raise the number in `plan(...)`.
2. **Add a purple highlight colour.** Write a *new* migration that changes the `color` check on `highlights`. Don't edit the old migration. Add a test that `'purple'` is accepted and `'orange'` isn't.
3. **Break a rule and watch it fail.** Temporarily change `"Owner reads"` on `bookmarks` to `using (true)`, run the tests, read which test fails and why, then undo it.
4. **Explain in two sentences** why the API refuses HS256 tokens even when every claim inside them is correct.
5. **Add `GET /api/v1/version`** that needs sign-in and returns the version. Write the tests first: one that passes with a valid token, one that gets 401 without.

## Not in this module

- No Supabase cloud project is created yet. The migrations run on plain Postgres here and in CI. Creating the dev project is the first step of module 2, and needs your go-ahead.
- No importer, no app screens, no website.

## Next

- **Module 2 — Content import.** Create the Supabase dev project; import Śrī Īśopaniṣad (wave 0) from vedabase.cc and the Śrīmad-Bhāgavatam 10.14–12 compilation from its checked EPUB, with the checks from content plan §7.
- **Module 3 — Design tokens and the app shell.** Settle the reading font (Newsreader lacks letters with a dot below, so it would fail NFR-07); generate Flutter and CSS themes; build the Library, Audiobooks and Notes tabs.
