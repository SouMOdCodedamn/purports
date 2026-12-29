# Security

## Reporting a problem

If you find a security problem, please don't open a public issue. Contact the repository owner privately through GitHub.

## How Purports protects data

- Every database table has row level security; tests fail if a new table doesn't (`supabase/tests/database/001-schema.test.sql`).
- Readers' highlights, notes, bookmarks and settings are visible only to their owner.
- Book text is readable only by signed-in readers, and only for editions with recorded permission or for invited beta testers.
- The API accepts only tokens signed with the Supabase project's asymmetric signing keys (ADR-0004).
- Secrets are never committed. The Supabase service role key exists only on the server.

## If a secret is ever committed

Rotate it immediately in the Supabase dashboard (or wherever it was issued), then remove it from the repository history. Deleting the file in a new commit isn't enough, because the history is public.
