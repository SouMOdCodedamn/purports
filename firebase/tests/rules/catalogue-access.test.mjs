// Who can see book titles and book text. Ported from the Postgres tests in module 1
// (002-catalogue-access), plus the checks Firestore needs: list queries and role claim shapes.

import { describe, it, before, after, beforeEach } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { as, seed, startEnvironment } from './helpers.mjs';

let env;
before(async () => {
  env = await startEnvironment();
});
after(async () => {
  await env.cleanup();
});

const passage = { chapterId: 'bg.2', ordinal: 47, blocks: [{ kind: 'translation', body: 'made-up text', hash: '0'.repeat(64) }] };

beforeEach(async () => {
  await env.clearFirestore();
  await seed(env, {
    'shelves/gita-and-practice': { title: 'Gītā and practice', order: 3 },
    'books/bg': { title: 'Bhagavad-gītā As It Is', kind: 'verse', shelf: 'gita-and-practice' },
    // Published, permission granted: readers see it.
    'editions/bg-en-open': { bookCode: 'bg', published: true, permissionStatus: 'granted', publishedVersion: 1 },
    'editions/bg-en-open/chapters/bg.2': { title: 'Contents of the Gītā Summarized', ordinal: 2 },
    'editions/bg-en-open/passages/bg.2.47': passage,
    // Published, permission still requested: only beta testers and staff.
    'editions/bg-en-waiting': { bookCode: 'bg', published: true, permissionStatus: 'requested', publishedVersion: 1 },
    'editions/bg-en-waiting/passages/bg.2.47': passage,
    // Not published: only staff.
    'editions/bg-en-draft': { bookCode: 'bg', published: false, permissionStatus: 'granted', publishedVersion: 0 },
    'editions/bg-en-draft/passages/bg.2.47': passage,
  });
});

describe('visitors who are not signed in', () => {
  it('can read and list book titles and shelves', async () => {
    const db = as(env, 'visitor');
    await assertSucceeds(db.doc('books/bg').get());
    await assertSucceeds(db.collection('books').get());
    await assertSucceeds(db.collection('shelves').get());
  });

  it('cannot read book text, even of an open edition', async () => {
    const db = as(env, 'visitor');
    await assertFails(db.doc('editions/bg-en-open/passages/bg.2.47').get());
    await assertFails(db.doc('editions/bg-en-open').get());
    await assertFails(db.doc('editions/bg-en-open/chapters/bg.2').get());
  });
});

describe('signed-in readers', () => {
  it('can read passages and chapters of a published edition with permission', async () => {
    const db = as(env, 'reader-a');
    await assertSucceeds(db.doc('editions/bg-en-open').get());
    await assertSucceeds(db.doc('editions/bg-en-open/passages/bg.2.47').get());
    await assertSucceeds(db.doc('editions/bg-en-open/chapters/bg.2').get());
    await assertSucceeds(db.collection('editions/bg-en-open/passages').get());
  });

  it('cannot read an edition still waiting for permission', async () => {
    const db = as(env, 'reader-a');
    await assertFails(db.doc('editions/bg-en-waiting').get());
    await assertFails(db.doc('editions/bg-en-waiting/passages/bg.2.47').get());
    await assertFails(db.collection('editions/bg-en-waiting/passages').get());
  });

  it('cannot read an unpublished edition', async () => {
    const db = as(env, 'reader-a');
    await assertFails(db.doc('editions/bg-en-draft/passages/bg.2.47').get());
  });

  it('can list editions only by asking for the open ones', async () => {
    const db = as(env, 'reader-a');
    await assertSucceeds(
      db.collection('editions').where('published', '==', true).where('permissionStatus', '==', 'granted').get(),
    );
    // Rules are not filters: a query that could return a closed edition is refused outright.
    await assertFails(db.collection('editions').get());
    await assertFails(db.collection('editions').where('published', '==', true).get());
  });

  it('cannot write titles or book text', async () => {
    const db = as(env, 'reader-a');
    await assertFails(db.doc('books/bg').update({ title: 'Changed' }));
    await assertFails(db.doc('books/xyz').set({ title: 'New book' }));
    await assertFails(db.doc('editions/bg-en-open/passages/bg.2.47').update({ ordinal: 1 }));
    await assertFails(db.doc('editions/bg-en-draft').update({ published: true }));
  });
});

describe('beta testers', () => {
  it('can read a published edition still waiting for permission', async () => {
    const db = as(env, 'beta-1');
    await assertSucceeds(db.doc('editions/bg-en-waiting/passages/bg.2.47').get());
    await assertSucceeds(db.collection('editions').where('published', '==', true).get());
  });

  it('cannot read an unpublished edition', async () => {
    await assertFails(as(env, 'beta-1').doc('editions/bg-en-draft/passages/bg.2.47').get());
  });
});

describe('content managers', () => {
  it('can read unpublished editions, to check an import before publishing', async () => {
    const db = as(env, 'manager-1');
    await assertSucceeds(db.doc('editions/bg-en-draft/passages/bg.2.47').get());
    await assertSucceeds(db.collection('editions').get());
  });

  it('cannot write from the app; imports go through the server', async () => {
    const db = as(env, 'manager-1');
    await assertFails(db.doc('editions/bg-en-draft/passages/bg.2.47').update({ ordinal: 1 }));
    await assertFails(db.doc('editions/bg-en-draft').update({ published: true }));
  });
});

describe('role claims in the wrong shape grant nothing', () => {
  it('a role written as text instead of a list', async () => {
    const db = env.authenticatedContext('odd-1', { roles: 'content_manager' }).firestore();
    await assertFails(db.doc('editions/bg-en-draft/passages/bg.2.47').get());
  });

  it('a role written as a map', async () => {
    const db = env.authenticatedContext('odd-2', { roles: { content_manager: true } }).firestore();
    await assertFails(db.doc('editions/bg-en-draft/passages/bg.2.47').get());
  });
});

describe('everything not listed in the rules', () => {
  it('is closed to everyone', async () => {
    for (const who of ['visitor', 'reader-a', 'manager-1']) {
      const db = as(env, who);
      await assertFails(db.doc('secrets/anything').get());
      await assertFails(db.doc('secrets/anything').set({ a: 1 }));
    }
  });
});
