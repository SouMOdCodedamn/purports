# Security

## Reporting a problem

If you find a security problem, please don't open a public issue. Report it privately through GitHub's **Report a vulnerability** button on the Security tab, or contact the repository owner privately.

## How Purports protects data

- **Default deny.** Firestore refuses anything `firebase/firestore.rules` does not allow. Every rule has tests that run against the emulator in CI, including tests for refusals.
- **Private data stays private.** Readers' highlights, notes, bookmarks, collections, reading position and settings live under `users/{uid}` and only that signed-in user can read or change them. Links between them (a note on a highlight, a highlight in a collection) must point to the same user's documents.
- **Every write is checked.** Only known fields, right types, sensible sizes; timestamps must come from the server's clock.
- **Book text** is readable only by signed-in readers, and only for editions that are published with recorded permission, or by invited beta testers. Only the server writes it.
- **Roles** (admin, content manager, beta tester) are custom claims set only by the server's Admin SDK. The app cannot give itself a role.
- **The API** accepts only Firebase ID tokens signed RS256 with Google's published keys, for this project, with a past sign-in time (ADR-0006). Deleting an account needs a sign-in in the last five minutes.
- **Logs** record a short fingerprint instead of a user id.
- **Dependencies and code** are checked in CI: `npm audit`, `pip-audit`, CodeQL code scanning, and weekly Dependabot updates.

## Secrets

- Never commit secrets, `.env` files or service account key files. `.gitignore` blocks the common names, but check before every commit.
- The Firebase web and Android config (API key, project id, app id) is **not** a secret; it identifies the project. Security comes from the rules, and later from App Check.
- The Admin SDK credentials exist only on the server, as the host's service account or Application Default Credentials, never in the app, the website or this repository.

## If a secret is ever committed

Revoke it immediately where it was issued (for a service account key: Google Cloud console, IAM, Service accounts, Keys, delete). Then remove it from the repository history. Deleting the file in a new commit isn't enough, because the history is public.

## Recommended repository settings (owner)

Turn on, under Settings, Code security: **Secret scanning**, **Push protection**, **Dependabot alerts** and **Private vulnerability reporting**. All are free for public repositories.
