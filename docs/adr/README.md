# Architecture decision records

Each record explains one important choice: the problem, the options, what we chose, why it fits Purports, and when to think again. Records are never rewritten after they're accepted; a new record replaces an old one.

| # | Decision | Status |
| --- | --- | --- |
| [0001](0001-one-repository.md) | One repository for the app, website, API and database | Accepted |
| [0002](0002-data-access-rule.md) | Who writes what: phones, the API and the import worker | Accepted |
| [0003](0003-passage-content-model.md) | Books stored as passages and blocks with permanent references | Accepted |
| [0004](0004-verify-tokens-with-signing-keys.md) | Check sign-in tokens with Supabase's public signing keys | Accepted |
| [0005](0005-reader-uses-structured-data.md) | The reader shows structured data; EPUB is for intake and downloads | Accepted |

Template: [0000-template.md](0000-template.md)
