// A reader's own data is theirs alone. Ported from module 1's Postgres tests
// (003-reader-data-privacy). Each refusal here is an attack: reading, changing, deleting or
// planting data in someone else's space, or linking to someone else's highlight.

import { describe, it, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  as, bookmark, collection, highlight, note, profile, seed, serverTime, startEnvironment, stored,
  EDITION, REF,
} from './helpers.mjs';

let env;
before(async () => {
  env = await startEnvironment();
});
after(async () => {
  await env.cleanup();
});

const A = 'users/reader-a';
const B = 'users/reader-b';

beforeEach(async () => {
  await env.clearFirestore();
  await seed(env, {
    [`${A}/highlights/ha`]: stored.highlight(),
    [`${B}/highlights/hb`]: stored.highlight({ color: 'blue' }),
    [`${A}/collections/ca`]: stored.collection(),
  });
});

describe('the owner', () => {
  it('can create, read, change and delete their own highlight', async () => {
    const db = as(env, 'reader-a');
    await assertSucceeds(db.doc(`${A}/highlights/h1`).set(highlight()));
    const snapshot = await assertSucceeds(db.doc(`${A}/highlights/h1`).get());
    assert.equal(snapshot.data().color, 'yellow');
    await assertSucceeds(db.doc(`${A}/highlights/h1`).update({ color: 'green', updatedAt: serverTime() }));
    await assertSucceeds(db.doc(`${A}/highlights/h1`).delete());
  });

  it('can list all of their own highlights', async () => {
    const snapshot = await assertSucceeds(as(env, 'reader-a').collection(`${A}/highlights`).get());
    assert.equal(snapshot.size, 1);
  });

  it('can create and update their profile, settings, bookmarks, notes and collections', async () => {
    const db = as(env, 'reader-a');
    await assertSucceeds(db.doc(A).set(profile()));
    await assertSucceeds(db.doc(A).update({ 'prefs.theme': 'night', updatedAt: serverTime() }));
    await assertSucceeds(db.doc(`${A}/bookmarks/${EDITION}~${REF}`).set(bookmark()));
    await assertSucceeds(db.doc(`${A}/notes/n1`).set(note()));
    await assertSucceeds(db.doc(`${A}/collections/c1`).set(collection()));
  });

  it('can hang a note on their own highlight', async () => {
    await assertSucceeds(as(env, 'reader-a').doc(`${A}/notes/n1`).set(note({ highlightId: 'ha' })));
  });

  it('can put their own highlight in their own collection', async () => {
    await assertSucceeds(
      as(env, 'reader-a').doc(`${A}/collections/ca/items/ha`).set({ addedAt: serverTime() }),
    );
  });
});

describe('another reader', () => {
  it('cannot read someone else’s highlight, or list them', async () => {
    const db = as(env, 'reader-b');
    await assertFails(db.doc(`${A}/highlights/ha`).get());
    await assertFails(db.collection(`${A}/highlights`).get());
  });

  it('cannot change or delete someone else’s highlight', async () => {
    const db = as(env, 'reader-b');
    await assertFails(db.doc(`${A}/highlights/ha`).update({ color: 'pink', updatedAt: serverTime() }));
    await assertFails(db.doc(`${A}/highlights/ha`).delete());
  });

  it('cannot plant data in someone else’s space', async () => {
    const db = as(env, 'reader-b');
    await assertFails(db.doc(`${A}/highlights/planted`).set(highlight()));
    await assertFails(db.doc(A).set(profile()));
    await assertFails(db.doc(`${A}/notes/planted`).set(note()));
  });

  it('cannot read someone else’s profile, notes, progress or collections', async () => {
    const db = as(env, 'reader-b');
    await assertFails(db.doc(A).get());
    await assertFails(db.collection(`${A}/notes`).get());
    await assertFails(db.collection(`${A}/progress`).get());
    await assertFails(db.collection(`${A}/collections`).get());
  });

  it('cannot list every reader', async () => {
    await assertFails(as(env, 'reader-b').collection('users').get());
  });
});

describe('links to someone else’s data', () => {
  it('a note cannot hang on another reader’s highlight', async () => {
    // hb exists, but under reader-b. Under reader-a's own path it does not, so this is refused.
    await assertFails(as(env, 'reader-a').doc(`${A}/notes/n1`).set(note({ highlightId: 'hb' })));
  });

  it('a highlight id cannot climb out of the reader’s own path', async () => {
    const escape = '../../reader-b/highlights/hb';
    await assertFails(as(env, 'reader-a').doc(`${A}/notes/n2`).set(note({ highlightId: escape })));
  });

  it('a collection cannot hold another reader’s highlight', async () => {
    await assertFails(
      as(env, 'reader-a').doc(`${A}/collections/ca/items/hb`).set({ addedAt: serverTime() }),
    );
  });

  it('an item needs a collection that exists', async () => {
    await assertFails(
      as(env, 'reader-a').doc(`${A}/collections/missing/items/ha`).set({ addedAt: serverTime() }),
    );
  });
});

describe('visitors who are not signed in', () => {
  it('cannot read or write any reader’s data', async () => {
    const db = as(env, 'visitor');
    await assertFails(db.doc(`${A}/highlights/ha`).get());
    await assertFails(db.doc(`${A}/highlights/new`).set(highlight()));
    await assertFails(db.doc(A).set(profile()));
  });
});

describe('account deletion', () => {
  it('the app cannot delete the profile itself; the API erases the whole account (DELETE /api/v1/me)', async () => {
    await seed(env, { [A]: { ...profile(), createdAt: new Date(), updatedAt: new Date() } });
    await assertFails(as(env, 'reader-a').doc(A).delete());
  });

  it('even the owner cannot use folders the rules do not list', async () => {
    await assertFails(as(env, 'reader-a').doc(`${A}/secrets/x`).set({ a: 1 }));
    await assertFails(as(env, 'reader-a').doc(`${A}/secrets/x`).get());
  });
});
