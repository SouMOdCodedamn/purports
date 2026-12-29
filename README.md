# Purports

A calm, mobile-first app for reading, hearing and studying Śrīla Prabhupāda's books verse by verse: the original text, word meanings, translation and purport, with audiobooks, highlights and notes that follow you across devices.

## Status

| Part | State |
| --- | --- |
| Firestore security rules and data layout | **Built and tested** (module 2): 66 emulator tests in CI |
| Catalogue: 6 shelves, 35 books (titles and codes) | **Built and tested** (module 2): 6 checks |
| API: Firebase sign-in checks, `/health`, `GET` and `DELETE /api/v1/me` | **Built and tested** (module 2): 38 tests |
| CI: rules, API, dependency audits, CodeQL, Dependabot | **Built** (module 2) |
| Content import (vedabase.cc, the compiled Bhāgavatam EPUB) | Next (module 3) |
| Flutter app | Planned (module 4 onwards) |
| Website (landing, legal, account deletion) | Planned |

The backend moved from Supabase to Firebase before content import began ([ADR-0006](docs/adr/0006-firebase-replaces-supabase.md)). Module 1's Postgres work is kept in the history of the `module-1-foundation` branch.

Planning documents (requirements, architecture review, content plan) live in the Purports project in Claude: `Plans/Product requirements - Phase A.md`, `Plans/Architecture review and release plan.md` and `Plans/Book list and content import plan.md`.

## Repository map

```
firebase/          Firestore security rules, indexes, emulator tests
content/catalogue/ shelves and books (titles and codes only)
services/api/      Python FastAPI service
docs/adr/          architecture decision records
docs/modules/      what each module built, why, and exercises
.github/           CI workflows, Dependabot, pull request template
apps/mobile/       Flutter app (from module 4)
apps/web/          Next.js website (later)
```

## Run the checks

```bash
cd firebase && npm ci && npm test                       # rules (needs Node 22+ and Java 25+)
cd services/api && pip install -e ".[dev]" && pytest    # API
```

Full set-up steps: [docs/modules/02-firebase-foundation.md](docs/modules/02-firebase-foundation.md).

## Rules for this repository

- **No secrets.** Keys go in `.env` files (ignored by Git) or GitHub secrets. The Firebase Admin SDK credentials never go in the app, the website or this repository. See [SECURITY.md](SECURITY.md).
- **No book text.** This repository is public. Only titles, codes and metadata are committed. Book text lives in Firestore, and only editions with recorded permission are shown to readers ([ADR-0005](docs/adr/0005-reader-uses-structured-data.md)).
- **One module per pull request.** CI must be green before merging. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Rights

The code has no open-source licence yet, so all rights are reserved. The books, translations, purports and recordings belong to their rights holders and are not included here.
