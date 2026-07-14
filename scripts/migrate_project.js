/**
 * Migrates ALL data from the OLD Firebase project (rrb-preparation-app) into a
 * NEW Firebase project (e.g. vettri-academy):
 *
 *   • Firestore  — every top-level collection + nested sub-collections
 *                  (users, courses, purchases, quizzes/{id}/questions, quizResults, ...)
 *   • Auth users — uid, email, displayName, photoURL, providerData (Google sign-in)
 *                  and, if hash params are supplied, the password hashes too.
 *
 * It is idempotent: re-running overwrites target docs with the latest source data.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * SETUP (one time)
 *   1. SOURCE key (old project):
 *      Firebase Console → project "rrb-preparation-app" → ⚙ Project Settings →
 *      Service accounts → "Generate new private key"
 *      → save as  scripts/serviceAccountKey.json
 *
 *   2. TARGET key (new project — create the project first, see MIGRATION.md):
 *      Firebase Console → project "vettri-academy" → ⚙ Project Settings →
 *      Service accounts → "Generate new private key"
 *      → save as  scripts/serviceAccountKey.target.json
 *
 *   3. cd scripts && npm install
 *
 * RUN
 *   cd scripts
 *   node migrate_project.js                 # dry run: prints what WOULD be copied
 *   node migrate_project.js --commit        # actually writes to the new project
 *
 * OPTIONAL — preserve email/password logins (Google sign-in is preserved either way):
 *   Get the SOURCE project's password hash parameters:
 *   Console → Authentication → Users → ⋮ (top-right) → "Password hash parameters".
 *   Then pass them as env vars (PowerShell example):
 *
 *     $env:HASH_KEY="base64_signer_key..."
 *     $env:HASH_SALT_SEPARATOR="Bw=="
 *     $env:HASH_ROUNDS="8"
 *     $env:HASH_MEM_COST="14"
 *     node migrate_project.js --commit
 *
 *   Without these, users are still migrated but email/password users must use
 *   "Forgot password" once (Google sign-in keeps working).
 * ─────────────────────────────────────────────────────────────────────────────
 */

const path = require('path');
const admin = require('firebase-admin');

const COMMIT = process.argv.includes('--commit');

function loadKey(file, label) {
  const p = path.join(__dirname, file);
  try {
    return require(p);
  } catch (e) {
    console.error(
      `\n✗ Missing ${label} service account key:\n  ${p}\n\n` +
        'Firebase Console → Project Settings → Service accounts → ' +
        '"Generate new private key", then save it at the path above.\n'
    );
    process.exit(1);
  }
}

const sourceKey = loadKey('serviceAccountKey.json', 'SOURCE (old project)');
const targetKey = loadKey('serviceAccountKey.target.json', 'TARGET (new project)');

if (sourceKey.project_id === targetKey.project_id) {
  console.error(
    `\n✗ SOURCE and TARGET are the same project ("${sourceKey.project_id}").\n` +
      '  The target key must be from the NEW project. Aborting.\n'
  );
  process.exit(1);
}

const sourceApp = admin.initializeApp(
  { credential: admin.credential.cert(sourceKey) },
  'source'
);
const targetApp = admin.initializeApp(
  { credential: admin.credential.cert(targetKey) },
  'target'
);

const srcDb = sourceApp.firestore();
const tgtDb = targetApp.firestore();
const srcAuth = sourceApp.auth();
const tgtAuth = targetApp.auth();

let docCount = 0;
let collCount = 0;

/** Recursively copy a source collection ref into the matching target collection ref. */
async function copyCollection(srcColl, tgtColl, depth) {
  const snap = await srcColl.get();
  if (snap.empty) return;
  collCount++;
  const indent = '  '.repeat(depth);
  console.log(`${indent}• ${srcColl.path}  (${snap.size} docs)`);

  for (const doc of snap.docs) {
    docCount++;
    if (COMMIT) {
      await tgtColl.doc(doc.id).set(doc.data());
    }
    // Recurse into any sub-collections of this document.
    const subColls = await doc.ref.listCollections();
    for (const sub of subColls) {
      await copyCollection(sub, tgtColl.doc(doc.id).collection(sub.id), depth + 1);
    }
  }
}

async function migrateFirestore() {
  console.log('\n=== Firestore ===');
  const topColls = await srcDb.listCollections();
  if (topColls.length === 0) {
    console.log('  (no collections found in source)');
    return;
  }
  for (const coll of topColls) {
    await copyCollection(coll, tgtDb.collection(coll.id), 1);
  }
}

function buildHashOptions() {
  const { HASH_KEY, HASH_SALT_SEPARATOR, HASH_ROUNDS, HASH_MEM_COST } = process.env;
  if (!HASH_KEY) return undefined;
  return {
    hash: {
      algorithm: 'SCRYPT',
      key: Buffer.from(HASH_KEY, 'base64'),
      saltSeparator: Buffer.from(HASH_SALT_SEPARATOR || '', 'base64'),
      rounds: parseInt(HASH_ROUNDS || '8', 10),
      memoryCost: parseInt(HASH_MEM_COST || '14', 10),
    },
  };
}

async function migrateAuth() {
  console.log('\n=== Auth users ===');
  const hashOpts = buildHashOptions();
  if (!hashOpts) {
    console.log(
      '  (no HASH_KEY env set → passwords NOT copied; Google sign-in still works,\n' +
        '   email/password users must use "Forgot password" once)'
    );
  }

  const toImport = [];
  let nextPageToken;
  do {
    const res = await srcAuth.listUsers(1000, nextPageToken);
    for (const u of res.users) {
      const rec = {
        uid: u.uid,
        email: u.email || undefined,
        emailVerified: u.emailVerified,
        displayName: u.displayName || undefined,
        photoURL: u.photoURL || undefined,
        disabled: u.disabled,
        providerData: u.providerData.map((p) => ({
          uid: p.uid,
          providerId: p.providerId,
          email: p.email || undefined,
          displayName: p.displayName || undefined,
          photoURL: p.photoURL || undefined,
        })),
      };
      if (hashOpts && u.passwordHash) {
        rec.passwordHash = Buffer.from(u.passwordHash, 'base64');
        if (u.passwordSalt) rec.passwordSalt = Buffer.from(u.passwordSalt, 'base64');
      }
      toImport.push(rec);
    }
    nextPageToken = res.pageToken;
  } while (nextPageToken);

  console.log(`  ${toImport.length} users found in source`);
  if (!COMMIT) return;

  // importUsers handles up to 1000 records per call.
  for (let i = 0; i < toImport.length; i += 1000) {
    const batch = toImport.slice(i, i + 1000);
    const result = await tgtAuth.importUsers(batch, hashOpts);
    console.log(
      `  imported batch ${i / 1000 + 1}: success=${result.successCount} fail=${result.failureCount}`
    );
    result.errors.forEach((e) =>
      console.warn(`    ✗ index ${e.index}: ${e.error.message}`)
    );
  }
}

(async () => {
  console.log(
    `\nMigration  ${sourceKey.project_id}  →  ${targetKey.project_id}\n` +
      (COMMIT ? '*** COMMIT MODE — writing to target ***' : '--- DRY RUN (no writes). Add --commit to apply. ---')
  );
  await migrateAuth();
  await migrateFirestore();
  console.log(
    `\n✓ Done. Collections: ${collCount}, documents: ${docCount}.` +
      (COMMIT ? '' : '\n  (dry run — nothing was written. Re-run with --commit.)') +
      '\n'
  );
  process.exit(0);
})().catch((err) => {
  console.error('\n✗ Migration failed:', err);
  process.exit(1);
});
