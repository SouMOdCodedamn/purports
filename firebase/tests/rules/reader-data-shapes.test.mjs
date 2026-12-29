// What a reader's documents may contain. Ported from module 1's Postgres tests
// (005-reading-position-and-rules) and the table constraints. Firestore has no schema, so
// without these rules a buggy or hostile client could store anything, of any size.

import { describe, it, before, after, beforeEach } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  as, bookmark, collection, highlight, note, profile, progress, seed, serverTime, startEnvironment,
  stored, Timestamp, EDITION, REF,
} from './helpers.mjs';

let env;
before(async () => {
  env = await startEnvironment();
});
after(async () => {
  await env.cleanup();
});
beforeEach(async () => {
  await env.clearFirestore();
});

const A = 'users/reader-a';
const minutes = (n) => Timestamp.fromMillis(Date.now() + n * 60_000);
const me = () => as(env, 'reader-a');

describe('reading position: the newest wins', () => {
  const path = `${A}/progress/${EDITION}`;

  it('a later position replaces an earlier one', async () => {
    await assertSucceeds(me().doc(path).set(progress(minutes(-2))));
    await assertSucceeds(
      me().doc(path).update({ passageRef: 'bg.2.48', clientUpdatedAt: minutes(-1), updatedAt: serverTime() }),
    );
  });

  it('an older position, from a phone that was offline, is refused', async () => {
    await assertSucceeds(me().doc(path).set(progress(minutes(-1))));
    await assertFails(
      me().doc(path).update({ passageRef: 'bg.1.1', clientUpdatedAt: minutes(-5), updatedAt: serverTime() }),
    );
  });

  it('a time far in the future is refused, so a wrong clock cannot pin the position', async () => {
    await assertFails(me().doc(path).set(progress(minutes(60))));
  });

  it('the edition id in the path must look like one', async () => {
    await assertFails(me().doc(`${A}/progress/Not An Edition`).set(progress(minutes(-1))));
  });
});

describe('highlights', () => {
  const path = `${A}/highlights/h1`;
  const refused = [
    ['an unknown colour', { color: 'red' }],
    ['an empty range', { startOffset: 5, endOffset: 5 }],
    ['a backwards range', { startOffset: 9, endOffset: 2 }],
    ['an empty quote', { quote: '' }],
    ['a quote over 2,000 characters', { quote: 'x'.repeat(2001) }],
    ['a block hash that is not SHA-256 hex', { blockHash: 'not-a-hash' }],
    ['a passage reference in the wrong form', { passageRef: 'BG 2.47' }],
    ['a block number that is not a whole number', { blockOrdinal: 1.5 }],
    ['an extra field', { owner: 'reader-b' }],
    ['a made-up creation time', { createdAt: Timestamp.fromMillis(0) }],
    ['being created already deleted', { deletedAt: serverTime() }],
  ];
  for (const [what, change] of refused) {
    it(`refuses ${what}`, async () => {
      await assertFails(me().doc(path).set(highlight(change)));
    });
  }

  it('refuses a missing field', async () => {
    const { color, ...withoutColour } = highlight();
    await assertFails(me().doc(path).set(withoutColour));
  });

  it('refuses an id that could not have come from the app', async () => {
    await assertFails(me().doc(`${A}/highlights/${'x'.repeat(65)}`).set(highlight()));
  });

  describe('once saved', () => {
    beforeEach(async () => {
      await seed(env, { [path]: stored.highlight() });
    });

    it('keeps the passage and edition it belongs to', async () => {
      await assertFails(me().doc(path).update({ passageRef: 'bg.2.48', updatedAt: serverTime() }));
      await assertFails(me().doc(path).update({ editionId: 'bg-hi-vedabase', updatedAt: serverTime() }));
    });

    it('keeps its creation time', async () => {
      await assertFails(me().doc(path).update({ createdAt: serverTime(), updatedAt: serverTime() }));
    });

    it('takes the update time from the server, not the phone', async () => {
      await assertFails(me().doc(path).update({ color: 'green', updatedAt: minutes(0) }));
      await assertSucceeds(me().doc(path).update({ color: 'green', updatedAt: serverTime() }));
    });

    it('can be soft-deleted with the server time, and brought back', async () => {
      await assertFails(me().doc(path).update({ deletedAt: minutes(-60), updatedAt: serverTime() }));
      await assertSucceeds(me().doc(path).update({ deletedAt: serverTime(), updatedAt: serverTime() }));
      await assertSucceeds(me().doc(path).update({ deletedAt: null, updatedAt: serverTime() }));
    });

    it('can move to a new place in the passage when the text changes (re-anchoring)', async () => {
      await assertSucceeds(
        me().doc(path).update({ blockOrdinal: 4, startOffset: 3, endOffset: 15, blockHash: 'b'.repeat(64), updatedAt: serverTime() }),
      );
    });
  });
});

describe('bookmarks', () => {
  it('have one id per passage, so a passage cannot be bookmarked twice', async () => {
    await assertSucceeds(me().doc(`${A}/bookmarks/${EDITION}~${REF}`).set(bookmark()));
    await assertFails(me().doc(`${A}/bookmarks/another-id`).set(bookmark()));
    await assertFails(me().doc(`${A}/bookmarks/${EDITION}~bg.2.48`).set(bookmark()));
  });
});

describe('profile and reading settings', () => {
  const refused = [
    ['a text size above 2.0', { textScale: 2.5 }],
    ['a text size below 0.8', { textScale: 0.5 }],
    ['an unknown theme', { theme: 'neon' }],
    ['an unknown typeface', { typeface: 'comic' }],
    ['an unknown line spacing', { lineSpacing: 'huge' }],
    ['Wi-Fi only given as text', { wifiOnlyDownloads: 'yes' }],
  ];
  for (const [what, change] of refused) {
    it(`refuses ${what}`, async () => {
      const base = profile();
      await assertFails(me().doc(A).set({ ...base, prefs: { ...base.prefs, ...change } }));
    });
  }

  it('refuses an unknown reader type and an overlong name', async () => {
    await assertFails(me().doc(A).set(profile({ readerType: 'admin' })));
    await assertFails(me().doc(A).set(profile({ displayName: 'x'.repeat(81) })));
  });

  it('refuses a roles field: roles come only from the server, on the sign-in token', async () => {
    await assertFails(me().doc(A).set(profile({ roles: ['admin'] })));
  });

  it('accepts a profile without a name or reader type', async () => {
    const { displayName, readerType, ...minimal } = profile();
    await assertSucceeds(me().doc(A).set(minimal));
  });
});

describe('notes and collections', () => {
  it('refuse an empty note and one over 10,000 characters', async () => {
    await assertFails(me().doc(`${A}/notes/n1`).set(note({ body: '' })));
    await assertFails(me().doc(`${A}/notes/n1`).set(note({ body: 'x'.repeat(10_001) })));
  });

  it('refuse a collection with no name or a name over 80 characters', async () => {
    await assertFails(me().doc(`${A}/collections/c1`).set(collection({ name: '' })));
    await assertFails(me().doc(`${A}/collections/c1`).set(collection({ name: 'x'.repeat(81) })));
  });

  it('refuse a collection item with extra fields or a phone-made time', async () => {
    await seed(env, { [`${A}/collections/ca`]: stored.collection(), [`${A}/highlights/ha`]: stored.highlight() });
    await assertFails(me().doc(`${A}/collections/ca/items/ha`).set({ addedAt: serverTime(), note: 'x' }));
    await assertFails(me().doc(`${A}/collections/ca/items/ha`).set({ addedAt: minutes(0) }));
  });
});
