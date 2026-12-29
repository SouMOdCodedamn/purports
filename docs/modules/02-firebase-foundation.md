# Module 2: the foundation, rebuilt on Firebase

Module 1 built the backend on Supabase. Before content import began, the backend moved fully to Firebase ([ADR-0006](../adr/0006-firebase-replaces-supabase.md)). This module rebuilds the same foundation on Firestore, with the same promises: book text only for the right people, and each reader's data private to that reader. Content import becomes module 3.

## What was built

| Part | Where | Checked by |
| --- | --- | --- |
| Data layout | [ADR-0007](../adr/0007-firestore-data-layout.md) | — |
| Security rules | `firebase/firestore.rules` | 66 rules tests in the Firestore emulator (CI) |
| Catalogue, 6 shelves and 35 books | `content/catalogue/catalogue.json` | `firebase/tests/catalogue` |
| API sign-in check (Firebase ID tokens) | `services/api/app/auth.py` | `tests/test_auth.py`, `tests/test_certificates.py` |
| Account deletion, `DELETE /api/v1/me` | `services/api/app/accounts.py`, `routes/me.py` | `tests/test_account_deletion.py` |
| Security in CI | `.github/workflows/`, `.github/dependabot.yml` | npm audit, pip-audit, CodeQL, Dependabot |

## Eight ideas to take away

1. **Rules are the only wall.** The app talks to Firestore directly, so anyone can write their own client and send any request they like. Hiding a button protects nothing; only `firestore.rules` does. That is why every refusal has a test.
2. **Default deny.** Firestore refuses anything no rule allows. Each `match` opens exactly one kind of document, so a new collection is closed until someone writes a rule and a test for it.
3. **A schemaless database needs a schema somewhere.** Postgres refused a wrong colour or an extra column by itself. Firestore stores anything, so the rules check every write: `hasOnly` for allowed fields, types, sizes, allowed values.
4. **Never trust the phone's clock.** `createdAt` and `updatedAt` must equal `request.time`, the server's clock, which the app gets by sending `serverTimestamp()`. The one client time we keep, `clientUpdatedAt` for reading position, may not be more than five minutes ahead.
5. **Make uniqueness part of the id.** Firestore has no unique indexes. A bookmark's id is `edition~passage`, so a second bookmark on the same passage is the same document, not a duplicate.
6. **Roles belong to the server.** Roles are custom claims on the sign-in token, set only with the Admin SDK. A reader can write anything into their own profile, but a `roles` field there is refused and would mean nothing anyway.
7. **Rules are not filters.** A query is refused if it *could* return a document the caller may not read, even when none exists. Readers must ask for `published == true` and `permissionStatus == "granted"`; a bare "give me all editions" is refused.
8. **Dangerous actions need a fresh sign-in.** A valid token proves who someone is, not that they are the person holding the phone right now. Deleting an account needs `auth_time` within five minutes, and the reply on failure says nothing about the internal cause.

## Run it

```bash
# Rules and catalogue (needs Node 22+ and Java 25+)
cd firebase && npm ci && npm test

# API
cd services/api
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
ruff check . && ruff format --check . && mypy app && pytest && pip-audit --skip-editable
```

## How we know the tests work

A test that cannot fail proves nothing. These checks were each broken on purpose, and the tests failed:

- Highlights readable by any signed-in reader (rules): the privacy tests failed in CI.
- Ignore when the user signed in (API): two token tests failed.
- Skip the recent sign-in check before deleting an account (API): the deletion test failed.

## Exercises

1. Add a `language` field to reader preferences (`en` or `hi`). Write the failing test first, then change the rule.
2. Write a test showing that a beta tester still cannot read another reader's highlights. Does a rule need changing? Why not?
3. In the rules, `isDocId` runs before an id goes into an `exists()` path. Remove it and write a test with the id `../../reader-b/highlights/hb`. What happens, and why does the check matter?
4. Explain to a friend why `GoogleCertificates` refreshes at most once a minute for an unknown key id. What would an attacker do without that limit?
5. Count the reads and writes needed to open a verse, save a highlight and add it to a collection. Compare them with the free quota of 50,000 reads and 20,000 writes a day.

## Next

Module 3: content import. A worker on the server fetches from vedabase.cc's API (read-only, rate-limited, and only for editions with recorded permission) and reads the compiled Bhāgavatam EPUB. It checks everything it fetches before storing it and writes passages through the Admin SDK in batches that stay inside the daily write quota.

Before then, you need to create the Firebase project (steps in `Plans/Build status.md`).
