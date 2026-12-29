# 0002. Who writes what: phones, the API and the import worker

- Status: Superseded by [0006](0006-firebase-replaces-supabase.md). The rule itself carries over with Firebase names.
- Date: 2026-12-29
- From: Plans/Architecture review and release plan.md, decision D2

## Problem

Supabase lets the app talk to the database directly, protected by row level security (RLS). We also have a Python API. Without a rule, each feature picks a path at random, and security checks end up in different places.

## Options

1. **Everything through the API.** One place for every check. Every read and write takes an extra hop, offline sync gets harder, and the API must re-implement what RLS already does well.
2. **Everything direct to Supabase.** Fast and simple. Rate limits, moderation and anything involving other people are hard to express in RLS alone.
3. **Split by who the data is for.** Private data goes direct; shared data goes through the API.

## Decision

Option 3:

| Data | Path | Protected by |
| --- | --- | --- |
| A reader's own data: settings, position, bookmarks, highlights, notes, collections | App → Supabase directly | RLS: owner only |
| Book text and catalogue | App reads directly; only the import worker writes | RLS on reads; the worker uses the service role |
| Anything other people will see (posts, comments, follows, messages, reports; R2 onwards) | App → API → Supabase | API checks (rate limits, blocks, moderation) plus RLS |

The service role key exists only on the server. It is never in the app, the website or the repository.

## Why it fits Purports

Release 1 is almost entirely private reading data, which RLS handles completely and which needs to work offline. The API stays small until the social features arrive.

## Think again when

A private-data feature needs checks that RLS can't express, or reads become expensive enough to need an API-side cache.
