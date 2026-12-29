# Firebase: security rules and their tests

| File | What it is |
| --- | --- |
| `firestore.rules` | Who may read and write each kind of document. Nothing is allowed unless a rule allows it. |
| `firestore.indexes.json` | Index settings. Large text fields are left unindexed (ADR-0007). |
| `firebase.json` | Points the Firebase CLI at those files and sets up the emulator. |
| `tests/rules/` | Tests that run the real rules in the Firestore emulator. |
| `tests/catalogue/` | Tests of `content/catalogue/catalogue.json`. These need no emulator. |

The layout of the data, and the reasons for it, are in [ADR-0007](../docs/adr/0007-firestore-data-layout.md).

## Run the tests on your computer

You need Node.js 22 or newer and **Java 25 or newer** (the Firebase CLI 16 emulator needs it; [Temurin](https://adoptium.net) is free).

```bash
cd firebase
npm ci          # installs the exact versions in package-lock.json, including the Firebase CLI
npm test        # catalogue checks, then the rules tests in the emulator
```

The tests use the project id `demo-purports`. A `demo-` project needs no Firebase account, no login and no internet once the emulator has downloaded, and it can't touch a real project.

## Changing a rule

1. Write the test first, in `tests/rules/`. A test for a refusal is as important as a test for an allowed action.
2. Change `firestore.rules` until `npm test` passes.
3. Open a pull request. The **Firestore rules** workflow runs the same tests, and failed checks appear on the pull request with the emulator's reason.

## Deploying the rules (later, once the Firebase project exists)

```bash
npx firebase login
npx firebase deploy --only firestore:rules,firestore:indexes --project <your-project-id>
```

Deploy only from `main`, after CI is green. The rules in the Firebase console must always match this file.
