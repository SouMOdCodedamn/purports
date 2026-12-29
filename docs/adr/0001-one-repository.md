# 0001. One repository for the app, website, API and database

- Status: Accepted. The `supabase/` folder became `firebase/` ([0006](0006-firebase-replaces-supabase.md)).
- Date: 2026-12-29

## Problem

Purports has a Flutter app, a Next.js website, a Python API and a Supabase database. They share one data model and one set of design tokens. We need to decide where their code lives.

## Options

1. **One repository (monorepo).** One place to look; a change to the database and the app that uses it lands in one pull request; one CI setup. The repository grows, and CI must run only the checks for the parts that changed.
2. **One repository per part.** Each is small and independent. Changes that span parts need several pull requests kept in step by hand, and shared files (tokens, schema) get copied and drift.

## Decision

One repository:

```
apps/mobile         Flutter app            (module 3)
apps/web            Next.js website        (later module)
services/api        FastAPI service        (module 1)
supabase/           migrations, seed, tests (module 1)
packages/design-tokens                     (later module)
docs/               decisions and module notes
scripts/            helper scripts
```

Each CI workflow runs only when its own folder changes.

## Why it fits Purports

One student maintains everything. Fewer places to keep in step means fewer mistakes, and database changes can be reviewed next to the code that depends on them.

## Think again when

Separate teams own separate parts, or one part needs a release process the others can't share.
