// Checks the catalogue file the import worker loads into Firestore. No emulator needed.
// The same rules held in Postgres as constraints; in Firestore nothing enforces them, so a test must.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const catalogue = JSON.parse(
  readFileSync(new URL('../../../content/catalogue/catalogue.json', import.meta.url), 'utf8'),
);
const KINDS = ['verse', 'prose', 'song', 'compilation'];

test('there are 6 shelves and 35 books', () => {
  assert.equal(catalogue.shelves.length, 6);
  assert.equal(catalogue.books.length, 35);
});

test('shelf ids and orders are unique', () => {
  const ids = catalogue.shelves.map((s) => s.id);
  const orders = catalogue.shelves.map((s) => s.order);
  assert.equal(new Set(ids).size, ids.length);
  assert.equal(new Set(orders).size, orders.length);
  for (const id of ids) assert.match(id, /^[a-z]+(-[a-z]+)*$/);
});

test('book codes are unique, 2 to 6 lowercase letters, and fit a passage reference', () => {
  const codes = catalogue.books.map((b) => b.code);
  assert.equal(new Set(codes).size, codes.length);
  for (const code of codes) assert.match(code, /^[a-z]{2,6}$/);
});

test('every book has a title, an author, a known kind, a real shelf and a wave from 0 to 4', () => {
  const shelves = new Set(catalogue.shelves.map((s) => s.id));
  for (const book of catalogue.books) {
    assert.ok(book.title.length > 0 && book.title.length <= 200, book.code);
    assert.ok(book.author.length > 0, book.code);
    assert.ok(KINDS.includes(book.kind), `${book.code}: kind ${book.kind}`);
    assert.ok(shelves.has(book.shelf), `${book.code}: shelf ${book.shelf}`);
    assert.ok(Number.isInteger(book.wave) && book.wave >= 0 && book.wave <= 4, book.code);
  }
});

test('books on a shelf have distinct positions', () => {
  const seen = new Set();
  for (const book of catalogue.books) {
    const key = `${book.shelf}:${book.shelfOrder}`;
    assert.ok(!seen.has(key), `two books at ${key}`);
    seen.add(key);
  }
});

test('the file holds catalogue fields only, never book text', () => {
  const allowed = new Set(['code', 'title', 'author', 'kind', 'shelf', 'shelfOrder', 'wave']);
  for (const book of catalogue.books) {
    for (const key of Object.keys(book)) assert.ok(allowed.has(key), `${book.code}: unexpected ${key}`);
  }
});
