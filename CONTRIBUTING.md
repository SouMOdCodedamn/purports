# Contributing

## Workflow

1. One module or change per branch: `module-2-content-import`, `fix-highlight-colours`.
2. Write or update the tests with the change. Database rules get pgTAP tests; API code gets pytest tests.
3. Run the checks locally (see the README).
4. Open a pull request using the template. CI must be green before merging.
5. If the change alters an architectural choice, add a decision record in `docs/adr/`.

## Database changes

- Add a new file in `supabase/migrations/` named `YYYYMMDDHHMMSS_what_it_does.sql`. Never edit a migration that has already run anywhere.
- Every new table needs row level security turned on and at least one policy. Test 001 fails otherwise.
- Security definer functions go in the `private` schema with `set search_path = ''`.

## Commit messages

Short and in the present tense, saying what the change does: `Add bookmarks table and owner-only rules`.

## Never commit

Secrets, `.env` files, service role keys, book text, PDFs or EPUBs.
