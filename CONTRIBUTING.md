# Contributing

## Workflow

1. One module or change per branch: `module-3-content-import`, `fix-highlight-colours`.
2. Write or update the tests with the change. Security rules get emulator tests in `firebase/tests/rules/`; API code gets pytest tests.
3. Run the checks locally (see the README).
4. Open a pull request using the template. CI must be green before merging.
5. If the change alters an architectural choice, add a decision record in `docs/adr/`.

## Data and security rule changes

- A new kind of document needs a `match` block in `firebase/firestore.rules` and tests for who may and may not use it. Without a rule it stays closed.
- Every write rule checks the fields (`hasOnly`), their types and sizes, and takes times from `request.time`.
- An id that goes into an `exists()` or `get()` path is checked with `isDocId` first.
- If the layout changes, update ADR-0007 or add a new record.

## Commit messages

Short and in the present tense, saying what the change does: `Add bookmarks table and owner-only rules`.

## Never commit

Secrets, `.env` files, service account keys, book text, PDFs or EPUBs.
