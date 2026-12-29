# 0005. The reader shows structured data; EPUB is for intake and downloads

- Status: Accepted. Book text now lives in Firestore rather than Supabase ([0006](0006-firebase-replaces-supabase.md)).
- Date: 2026-12-29
- From: Plans/Book list and content import plan.md §11

## Problem

Source files arrive as PDFs and Word files, and readers like EPUB. Should the app's reader open EPUB files, or show text from the database?

## Options

1. **The reader opens EPUB files.** One file per book; standard format. It needs an EPUB engine (usually a web view) inside the app. Highlights have no stable block ids, verse-aware layout is hard, search across books needs a separate index, and offline downloads are whole books.
2. **The reader shows passages and blocks from the database (ADR-0003).** We build the reader ourselves, but control the layout, highlights, sync, search and chapter-sized downloads.

## Decision

Option 2 inside the app. EPUB is used at both ends:

- **Intake:** every source file is converted to a checked EPUB 3 first (diacritics fixed, structure found, character count matched, EPUBCheck clean), then imported into passages and blocks.
- **Download:** readers can download a book as EPUB, generated from the same data, once that edition's permission covers downloads.

**No book text in this repository.** It is public. Only titles, codes and metadata are committed. Imported text lives in the Supabase project, and source files stay out of Git (see `.gitignore`).

## Why it fits Purports

The core features (verse layout, highlights that survive corrections, "Prabhupāda on this verse", search across Kṛṣṇa/Krsna/Krishna) need to know what each line is. A plain file can't tell them.

## Think again when

We add a large library of general books with no verse structure, where a standard EPUB reader would serve readers just as well.
