# Purports

A calm, mobile-first app for reading, hearing and studying Śrīla Prabhupāda's books verse by verse: the original text, word meanings, translation and purport, with audiobooks, highlights and notes that follow you across devices.

## Status

| Part | State |
| --- | --- |
| Database: release 1 tables, security rules, seed | **Built and tested** (module 1): 50 pgTAP checks |
| API: settings, sign-in checks, `/health`, `/api/v1/me` | **Built and tested** (module 1): 14 tests |
| CI for database and API | **Built** (module 1) |
| Content import (vedabase.cc, uploaded files) | Next (module 2) |
| Flutter app | Planned (module 3 onwards) |
| Website (landing, legal, account deletion) | Planned |

Planning documents (requirements, architecture review, content plan) live in the Purports project in Claude: `Plans/Product requirements - Phase A.md`, `Plans/Architecture review and release plan.md` and `Plans/Book list and content import plan.md`.

## Repository map

```
supabase/          database: migrations, seed, pgTAP tests
services/api/      Python FastAPI service
scripts/db/        run the database tests on plain Postgres
docs/adr/          architecture decision records
docs/modules/      what each module built, why, and exercises
.github/           CI workflows and pull request template
apps/mobile/       Flutter app (from module 3)
apps/web/          Next.js website (later)
```

## Run the checks

```bash
scripts/db/test-local.sh                    # database (needs Postgres 16 + pgTAP)
cd services/api && pip install -e ".[dev]" && pytest   # API
```

Full set-up steps: [docs/modules/01-foundation.md](docs/modules/01-foundation.md).

## Rules for this repository

- **No secrets.** Keys go in `.env` files (ignored by Git) or GitHub secrets. The Supabase service role key never goes in the app or the website.
- **No book text.** This repository is public. Only titles, codes and metadata are committed. Book text lives in the Supabase project, and only editions with recorded permission are shown to readers ([ADR-0005](docs/adr/0005-reader-uses-structured-data.md)).
- **One module per pull request.** CI must be green before merging. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Rights

The code has no open-source licence yet, so all rights are reserved. The books, translations, purports and recordings belong to their rights holders and are not included here.
