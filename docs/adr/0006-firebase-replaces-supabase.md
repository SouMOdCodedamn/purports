# 0006. Firebase replaces Supabase as the backend

- Status: Accepted
- Date: 2026-12-29
- Replaces: [0002](0002-data-access-rule.md) (data access rule) and [0004](0004-verify-tokens-with-signing-keys.md) (token checks). [0003](0003-passage-content-model.md) still stands, but where its data is stored is now [0007](0007-firestore-data-layout.md).
- Decided by: the project owner, after reviewing the trade-offs below

## Problem

Module 1 built the backend on Supabase: Postgres tables, row level security and 50 pgTAP tests. Before content import began, the project owner decided to move fully to Firebase. This record sets down what that changes, so nobody later has to guess why the Postgres work was set aside, or what the switch cost.

## Options

1. **Stay on Supabase.** SQL, joins, cascading deletes and built-in full-text search. The schema is built and tested.
2. **Supabase for data, Firebase only for push notifications.** This was the recommendation before the decision.
3. **Move fully to Firebase**: Firestore for data, Firebase Authentication for sign-in, and the FastAPI service for privileged work.

## Decision

Option 3.

| Part | Before | Now |
| --- | --- | --- |
| Data | Postgres tables | Firestore (Standard edition) documents, laid out as in [0007](0007-firestore-data-layout.md) |
| Who may read or write | Row level security policies | Firestore security rules (`firebase/firestore.rules`), default deny |
| Tests for access rules | pgTAP on plain Postgres | `@firebase/rules-unit-testing` against the Firestore emulator, in CI |
| Sign-in | Supabase Auth | Firebase Authentication |
| Roles (admin, content manager, beta tester) | `app_roles` table | Custom claims on the ID token, set only by the Admin SDK on the server |
| API sign-in check | Supabase JWKS, ES256/RS256 | Google's published keys for Firebase ID tokens, RS256 only |
| Deleting an account | Foreign keys cascade | `DELETE /api/v1/me` erases the user's documents, then the sign-in record |
| Catalogue and book text writes | Service role key | Admin SDK with a service account, on the server only |

The rule from 0002 still applies, with new names. A reader's own data goes straight from the app to Firestore, guarded by rules. Book text is written only by the import worker. Anything other people will see goes through the API.

## What this costs (checked in Firebase's documentation, December 2026)

- **Cloud Storage needs the Blaze plan.** From 3 February 2026, every project on the free Spark plan lost access to Cloud Storage, and creating a bucket needs Blaze. Blaze still includes free usage, but it needs a billing account. Audio and EPUB downloads are not in release 1's first modules. Before they arrive we must choose between Blaze with budget alerts and another file host. That choice gets its own record.
- **Free-tier quotas:** 50,000 document reads, 20,000 writes and 20,000 deletes a day, and 1 GiB stored. A full import of the large books is tens of thousands of passages, so the importer must work in batches spread over several days and be safe to stop and resume (module 3).
- **No full-text search in Firestore.** Search needs another index later (a release 2 decision).
- **No joins and no cascading deletes.** Data that is read together is stored together, and deleting an account is a job the API does.
- **The emulator needs Java 25** (Firebase CLI 16), so rules tests run in CI, or on a computer with Java installed.
- **Public catalogue reads count against the quota.** Anyone can read book titles, so a scraper could use up reads. Mitigations: App Check before launch, and caching the catalogue in the app.

## What it gains

- Firestore's mobile SDKs keep an offline cache and send queued writes once the phone reconnects. The cache is on by default on Android; the website has to switch it on. Offline reading data comes almost for free.
- Sign-in, push notifications (FCM), Crashlytics and analytics live in one Google project, which suits an Android-first app.
- Firebase projects do not pause when idle. Supabase pauses free projects that see too little database activity over 7 days.

## Why it fits Purports

Release 1 is mostly a reader's private data plus read-only book text. Both fit documents and security rules well. The features that need SQL most (search, feeds, social graphs) are in later releases, and can use a dedicated index when they come.

## Think again when

- Search, feeds or reporting need many joins.
- Reads or writes regularly pass the free quotas, so Blaze is needed anyway and a per-operation price must be compared with a fixed-price database.
- Storage on Blaze is refused, and the other file host turns out unreliable.
