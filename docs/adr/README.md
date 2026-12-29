# Architecture decision records

Each record explains one important choice: the problem, the options, what we chose, why it fits Purports, and when to think again. Records are never rewritten after they're accepted; a new record replaces an old one, and only the old record's status line changes.

| # | Decision | Status |
| --- | --- | --- |
| [0001](0001-one-repository.md) | One repository for the app, website, API and database | Accepted |
| [0002](0002-data-access-rule.md) | Who writes what: phones, the API and the import worker | Superseded by 0006 |
| [0003](0003-passage-content-model.md) | Books stored as passages and blocks with permanent references | Accepted |
| [0004](0004-verify-tokens-with-signing-keys.md) | Check sign-in tokens with Supabase's public signing keys | Superseded by 0006 |
| [0005](0005-reader-uses-structured-data.md) | The reader shows structured data; EPUB is for intake and downloads | Accepted |
| [0006](0006-firebase-replaces-supabase.md) | Firebase replaces Supabase as the backend | Accepted |
| [0007](0007-firestore-data-layout.md) | How the data is laid out in Firestore | Accepted |

Template: [0000-template.md](0000-template.md)
