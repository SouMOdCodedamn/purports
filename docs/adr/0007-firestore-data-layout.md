# 0007. How the data is laid out in Firestore

- Status: Accepted
- Date: 2026-12-29
- Builds on: [0003](0003-passage-content-model.md) (passages, blocks, permanent references) and [0006](0006-firebase-replaces-supabase.md)

## Problem

Firestore charges for every document read and written. It cannot join one collection to another, and a security rule can look up only a few other documents. A layout copied table by table from Postgres would cost more and be harder to protect. We need a layout that keeps reading a verse cheap, keeps imports inside 20,000 writes a day, and lets security rules check ownership from the path alone.

## Options

1. **One document per block**, mirroring the `passage_blocks` table. A verse is about five documents, so five reads to show it and five writes to import it.
2. **One document per chapter** holding every verse. One read, but some chapters run to hundreds of verses with long purports. That comes near the 1 MiB document limit, and a reader downloads a whole chapter to see one verse.
3. **One document per passage, with its blocks inside it.** One read to show a verse and one write to import it.

## Decision

Option 3 for book text. Reader data lives under the reader's own user document, so the path itself says who owns it.

```
shelves/{shelfId}                        public: title, order
books/{bookCode}                         public: title, author, kind, shelf, shelfOrder, wave
editions/{editionId}                     bookCode, language, published, permissionStatus, publishedVersion, source…
  chapters/{chapterId}                   title, label, parentId, ordinal
  passages/{canonicalRef}                chapterId, ordinal, blocks: [{kind, body, hash}], prev, next, references…

users/{uid}                              displayName, readerType, prefs {theme, typeface, textScale, lineSpacing, wifiOnlyDownloads}
  progress/{editionId}                   passageRef, blockOrdinal, clientUpdatedAt
  bookmarks/{editionId}~{passageRef}     editionId, passageRef, deletedAt
  highlights/{highlightId}               editionId, passageRef, blockOrdinal, startOffset, endOffset, quote, blockHash, color, deletedAt
  notes/{noteId}                         highlightId (or null), editionId, passageRef, body, deletedAt
  collections/{collectionId}             name, deletedAt
    items/{highlightId}                  addedAt
```

Every user document except collection items also carries `createdAt` and `updatedAt`, and the rules require both to come from the server clock. Collection items carry only `addedAt`, also from the server clock.

### Choices inside the layout, and why

- **A passage's document ID is its permanent reference** (`bg.2.47`). Running an import again overwrites the same documents instead of making copies, so imports are safe to repeat and resume.
- **A bookmark's ID is `{editionId}~{passageRef}`.** Two bookmarks on one passage cannot exist, because they would be the same document. This replaces Postgres's unique index. To remove a bookmark, set `deletedAt`, so other devices learn it was removed.
- **Reading position: one document per edition, and the newest wins.** The rules accept an update only when `clientUpdatedAt` is later than the stored one. A phone that was offline cannot drag the position backwards. A time more than five minutes in the future is refused, so a wrong clock cannot pin the position.
- **Who can read book text is decided on the edition document.** The rules read `editions/{id}` to decide, so publishing or withdrawing a whole book is one write, not one per passage.
- **Roles are custom claims on the sign-in token** (`roles: ["content_manager"]`). Rules read them for free. Only the Admin SDK on the server can set them, so the app can never grant itself a role.
- **Links between a reader's own documents are checked with `exists()`.** A note may point to a highlight, and a collection may hold highlights, only if that highlight is under the same user. This replaces Postgres's composite foreign keys.
- **Large text fields are not indexed.** Passage `blocks`, highlight `quote` and note `body` are excluded from Firestore's automatic indexes (`firebase/firestore.indexes.json`). Nobody filters on them, and indexing them would slow writes and use storage.

## Why it fits Purports

The most frequent action is opening a verse: one document read. A book like the Gītā (about 700 verses) imports in about 700 writes. Ownership is decided by `users/{uid}` in the path, which rules check without any extra reads.

## Think again when

- Readers need search across their notes and highlights. Firestore can't do that, so it would need an index.
- A passage's blocks approach the 1 MiB limit (none do today), or translations into other languages need blocks shared across editions.
