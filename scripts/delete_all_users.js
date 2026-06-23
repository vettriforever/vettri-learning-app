/**
 * Deletes ALL users from Firebase Authentication AND all documents in the
 * Firestore `users` collection for the configured project.
 *
 * ⚠️  DESTRUCTIVE & IRREVERSIBLE. This removes every account — including the
 *     seeded admin (admin@rrb.com). Re-run `node seed_accounts.js` afterward to
 *     recreate an admin login.
 *
 * Safety: refuses to run unless you pass --yes (so it can't fire by accident).
 *
 * Setup (one time):
 *   1. Firebase Console -> Project Settings -> Service accounts
 *      -> "Generate new private key" -> save as scripts/serviceAccountKey.json
 *   2. cd scripts && npm install
 *
 * Run:
 *   cd scripts && node delete_all_users.js --yes
 */

const path = require('path');
const admin = require('firebase-admin');

if (!process.argv.includes('--yes')) {
  console.error(
    '\n⚠️  This will permanently delete ALL Auth users and ALL Firestore\n' +
      '   `users` documents (including the admin account).\n\n' +
      '   This cannot be undone. To proceed, re-run with the --yes flag:\n\n' +
      '     node delete_all_users.js --yes\n'
  );
  process.exit(1);
}

// Service account: prefer GOOGLE_APPLICATION_CREDENTIALS, else local file.
const keyPath =
  process.env.GOOGLE_APPLICATION_CREDENTIALS ||
  path.join(__dirname, 'serviceAccountKey.json');

let serviceAccount;
try {
  serviceAccount = require(keyPath);
} catch (e) {
  console.error(
    `\n✗ Could not load service account key at:\n  ${keyPath}\n\n` +
      'Download it from Firebase Console -> Project Settings -> Service accounts\n' +
      '-> "Generate new private key", and save it as scripts/serviceAccountKey.json\n'
  );
  process.exit(1);
}

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

const auth = admin.auth();
const db = admin.firestore();

/** Deletes every Firebase Auth user, paginating + batching (max 1000/call). */
async function deleteAllAuthUsers() {
  let deleted = 0;
  let failed = 0;
  let pageToken;
  do {
    const list = await auth.listUsers(1000, pageToken);
    const uids = list.users.map((u) => u.uid);
    if (uids.length > 0) {
      const result = await auth.deleteUsers(uids);
      deleted += result.successCount;
      failed += result.failureCount;
      result.errors.forEach((err) =>
        console.error(`   ! auth delete error (index ${err.index}):`, err.error.message)
      );
    }
    pageToken = list.pageToken;
  } while (pageToken);
  console.log(`  • auth: deleted ${deleted} user(s)` + (failed ? `, ${failed} failed` : ''));
}

/** Deletes every document in the `users` collection, batching (max 500/commit). */
async function deleteAllUserProfiles() {
  const snap = await db.collection('users').get();
  if (snap.empty) {
    console.log('  • firestore: users collection already empty');
    return;
  }
  let deleted = 0;
  const docs = snap.docs;
  for (let i = 0; i < docs.length; i += 500) {
    const batch = db.batch();
    docs.slice(i, i + 500).forEach((d) => batch.delete(d.ref));
    await batch.commit();
    deleted += Math.min(500, docs.length - i);
  }
  console.log(`  • firestore: deleted ${deleted} users/ document(s)`);
}

(async () => {
  console.log(`Deleting ALL users from "${serviceAccount.project_id}"...\n`);
  await deleteAllAuthUsers();
  await deleteAllUserProfiles();
  console.log('\n✓ Done. All accounts removed.');
  console.log('  Re-run `node seed_accounts.js` to recreate the admin login.\n');
  process.exit(0);
})().catch((err) => {
  console.error('\n✗ Delete failed:', err);
  process.exit(1);
});
