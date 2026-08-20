/**
 * Seeds DEVELOPMENT admin & user accounts into Firebase Auth + Firestore.
 *
 * Creates (idempotent — safe to re-run):
 *   admin@rrb.com / admin123   -> Firestore users/{uid}.role = 'admin'
 *   user@rrb.com  / user123    -> Firestore users/{uid}.role = 'user'
 *
 * ⚠️ These are throwaway dev credentials. The LIVE admin on vettri-academy-v2 is
 *    admin@vettriacademy.com — this script does NOT manage it. Seeding weak
 *    accounts into the live project would hand anyone who guesses `admin123`
 *    full write access to courses/quizzes and read access to every user's data,
 *    so running against the live project requires an explicit opt-in flag.
 *
 * Setup (one time):
 *   1. Firebase Console -> Project Settings -> Service accounts
 *      -> "Generate new private key" -> save as scripts/serviceAccountKey.target.json
 *   2. cd scripts && npm install
 *
 * Run:
 *   cd scripts && node seed_accounts.js                        # blocked on live
 *   cd scripts && node seed_accounts.js --allow-live-project   # explicit opt-in
 *
 * The Firestore document shape matches FirestoreService._userFromMap:
 *   { email, name, photoUrl, role, purchasedCourses }
 */

const path = require('path');
const admin = require('firebase-admin');

// The project the app actually ships against (see android/app/google-services.json).
const LIVE_PROJECT_ID = 'vettri-academy-v2';

// Service account: prefer GOOGLE_APPLICATION_CREDENTIALS, else the live-project key.
// (serviceAccountKey.json is the retired rrb-preparation-app key — its credentials
// no longer resolve, so it is deliberately not the default.)
const keyPath =
  process.env.GOOGLE_APPLICATION_CREDENTIALS ||
  path.join(__dirname, 'serviceAccountKey.target.json');

let serviceAccount;
try {
  serviceAccount = require(keyPath);
} catch (e) {
  console.error(
    `\n✗ Could not load service account key at:\n  ${keyPath}\n\n` +
      'Download it from Firebase Console -> Project Settings -> Service accounts\n' +
      '-> "Generate new private key", and save it as scripts/serviceAccountKey.target.json\n'
  );
  process.exit(1);
}

if (
  serviceAccount.project_id === LIVE_PROJECT_ID &&
  !process.argv.includes('--allow-live-project')
) {
  console.error(
    `\n✗ Refusing to seed dev accounts into the live project "${LIVE_PROJECT_ID}".\n\n` +
      '  This would create admin@rrb.com / admin123 with full admin rights in\n' +
      '  production. The live admin is admin@vettriacademy.com and is not managed\n' +
      '  by this script.\n\n' +
      '  If you really mean it, re-run with --allow-live-project\n'
  );
  process.exit(1);
}

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

const auth = admin.auth();
const db = admin.firestore();

const ACCOUNTS = [
  { email: 'admin@rrb.com', password: 'admin123', name: 'Admin', role: 'admin' },
  { email: 'user@rrb.com', password: 'user123', name: 'User', role: 'user' },
];

async function ensureAuthUser({ email, password, name }) {
  try {
    const existing = await auth.getUserByEmail(email);
    // Reset password & displayName so the documented defaults always work.
    await auth.updateUser(existing.uid, { password, displayName: name });
    console.log(`  • auth: updated existing ${email} (${existing.uid})`);
    return existing.uid;
  } catch (e) {
    if (e.code !== 'auth/user-not-found') throw e;
    const created = await auth.createUser({
      email,
      password,
      displayName: name,
      emailVerified: true,
    });
    console.log(`  • auth: created ${email} (${created.uid})`);
    return created.uid;
  }
}

async function ensureProfile(uid, { email, name, role }) {
  const ref = db.collection('users').doc(uid);
  const snap = await ref.get();
  const base = {
    email,
    name,
    photoUrl: null,
    role,
  };
  if (!snap.exists) {
    await ref.set({ ...base, purchasedCourses: [] });
    console.log(`  • firestore: created users/${uid} (role=${role})`);
  } else {
    // Preserve purchasedCourses; force email/name/role to documented defaults.
    await ref.set(base, { merge: true });
    console.log(`  • firestore: updated users/${uid} (role=${role})`);
  }
}

(async () => {
  console.log(`Seeding default accounts into "${serviceAccount.project_id}"...\n`);
  for (const acct of ACCOUNTS) {
    console.log(`${acct.email}:`);
    const uid = await ensureAuthUser(acct);
    await ensureProfile(uid, acct);
    console.log('');
  }
  console.log('✓ Done.\n');
  console.log('Default credentials:');
  console.log('  Admin -> admin@rrb.com / admin123');
  console.log('  User  -> user@rrb.com  / user123');
  process.exit(0);
})().catch((err) => {
  console.error('\n✗ Seeding failed:', err);
  process.exit(1);
});
