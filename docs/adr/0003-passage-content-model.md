# 0003. Books stored as passages and blocks with permanent references

- Status: Accepted. Storage moved from Postgres tables to Firestore documents in [0007](0007-firestore-data-layout.md); the model is unchanged.
- Date: 2026-12-29
- From: Plans/Architecture review and release plan.md D3; Plans/Book list and content import plan.md §7

## Problem

Highlights, bookmarks, reading positions, cross-references and (later) shared posts all point at a place in a book. If that place moves when a book is re-imported or corrected, everything that points at it breaks.

## Options

1. **Whole chapters as text or HTML.** Easy to import. Nothing inside a chapter can be pointed at reliably.
2. **Pages or character offsets in a whole book.** Every correction shifts every offset after it.
3. **Passages made of blocks, each passage with a permanent reference.** More tables, but each verse, paragraph or compilation entry has its own address.

## Decision

Option 3, in `supabase/migrations/20261229100000_catalogue.sql`:

- `books` → `editions` (a language and source) → `chapters` (nested for cantos and līlās) → `passages` → `passage_blocks`.
- Each passage has a `canonical_ref` such as `bg.2.47`, `sb.7.14.3-4` or `sbc.10.14.3.1`. It is the same in every edition and language and never changes once published.
- Each block has a `kind` (Devanagari, transliteration, word meanings, translation, purport, paragraph…) and a SHA-256 `content_hash`.
- A highlight stores its block, plus `canonical_ref`, block position, the quoted text and the hash. If a corrected import replaces the block, the highlight can be found again by those values.
- Composite foreign keys make the database itself refuse a block that claims a different edition from its passage, or a note attached to someone else's highlight.

## Why it fits Purports

These books are read verse by verse and quoted by reference. The reference is how readers already think ("Gītā 2.47").

## Think again when

A content type has no natural unit smaller than a chapter (for example, video), or the reference scheme can't express a new kind of source.
