// Shared set-up for the rules tests. Each test file starts one test environment against the
// Firestore emulator, using the real firestore.rules file.
//
// The people in these tests:
//   visitor        not signed in
//   reader-a       a signed-in reader (the owner, in privacy tests)
//   reader-b       another signed-in reader (the intruder)
//   beta-1         a beta tester (roles: ["beta_tester"])
//   manager-1      a content manager (roles: ["content_manager"])
// Text in these tests is made up. Book text never goes in this repository.

import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';

export const PROJECT_ID = 'demo-purports';
export const serverTime = () => firebase.firestore.FieldValue.serverTimestamp();
export const Timestamp = firebase.firestore.Timestamp;

export function startEnvironment() {
  return initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
}

export function as(env, who) {
  switch (who) {
    case 'visitor':
      return env.unauthenticatedContext().firestore();
    case 'beta-1':
      return env.authenticatedContext(who, { roles: ['beta_tester'] }).firestore();
    case 'manager-1':
      return env.authenticatedContext(who, { roles: ['content_manager'] }).firestore();
    default:
      return env.authenticatedContext(who, { email: `${who}@example.test` }).firestore();
  }
}

// Writes documents with the rules switched off, the way the server's Admin SDK would.
export async function seed(env, docs) {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const [path, data] of Object.entries(docs)) await db.doc(path).set(data);
  });
}

export const EDITION = 'bg-en-vedabase';
export const REF = 'bg.2.47';

export function highlight(overrides = {}) {
  return {
    editionId: EDITION,
    passageRef: REF,
    blockOrdinal: 3,
    startOffset: 0,
    endOffset: 12,
    quote: 'a made-up quote',
    blockHash: 'a'.repeat(64),
    color: 'yellow',
    createdAt: serverTime(),
    updatedAt: serverTime(),
    deletedAt: null,
    ...overrides,
  };
}

export function note(overrides = {}) {
  return {
    highlightId: null,
    editionId: EDITION,
    passageRef: REF,
    body: 'A made-up note.',
    createdAt: serverTime(),
    updatedAt: serverTime(),
    deletedAt: null,
    ...overrides,
  };
}

export function profile(overrides = {}) {
  return {
    displayName: 'Reader A',
    readerType: 'daily',
    prefs: {
      theme: 'paper',
      typeface: 'serif',
      textScale: 1.25,
      lineSpacing: 'comfort',
      wifiOnlyDownloads: true,
    },
    createdAt: serverTime(),
    updatedAt: serverTime(),
    ...overrides,
  };
}

export function progress(clientUpdatedAt, overrides = {}) {
  return {
    passageRef: REF,
    blockOrdinal: 0,
    clientUpdatedAt,
    createdAt: serverTime(),
    updatedAt: serverTime(),
    ...overrides,
  };
}

export function bookmark(overrides = {}) {
  return {
    editionId: EDITION,
    passageRef: REF,
    createdAt: serverTime(),
    updatedAt: serverTime(),
    deletedAt: null,
    ...overrides,
  };
}

export function collection(overrides = {}) {
  return {
    name: 'Verses to learn',
    createdAt: serverTime(),
    updatedAt: serverTime(),
    deletedAt: null,
    ...overrides,
  };
}

// Documents as if saved a day ago, for seeding before a test.
export const stored = {
  highlight: (overrides = {}) => ({
    ...highlight(),
    createdAt: Timestamp.fromMillis(Date.now() - 86_400_000),
    updatedAt: Timestamp.fromMillis(Date.now() - 86_400_000),
    ...overrides,
  }),
  collection: (overrides = {}) => ({
    ...collection(),
    createdAt: Timestamp.fromMillis(Date.now() - 86_400_000),
    updatedAt: Timestamp.fromMillis(Date.now() - 86_400_000),
    ...overrides,
  }),
};
