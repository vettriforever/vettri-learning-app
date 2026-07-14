/**
 * Creates/promotes ONE admin account on the CURRENT project (vettri-academy-v2):
 * Firebase Auth user (emailVerified) + Firestore profile with role=admin.
 *
 * Usage: node create_admin_target.js <email> <password> [name]
 *   - password must be at least 12 chars (enforced below).
 *
 * Uses serviceAccountKey.target.json (vettri-academy-v2).
 */
const admin = require('firebase-admin');
const sa = require('./serviceAccountKey.target.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const auth = admin.auth();
const db = admin.firestore();

const email = process.argv[2];
const password = process.argv[3];
const name = process.argv[4] || 'Admin';

if (!email || !password) {
  console.error('Usage: node create_admin_target.js <email> <password> [name]');
  process.exit(1);
}
if (password.length < 12) {
  console.error('✗ Password too weak: use at least 12 characters (mix letters, numbers, symbols).');
  process.exit(1);
}

(async () => {
  console.log(`• project: ${sa.project_id}`);
  let uid;
  try {
    const u = await auth.getUserByEmail(email);
    await auth.updateUser(u.uid, { password, displayName: name, emailVerified: true });
    uid = u.uid;
    console.log(`• auth: updated existing ${email} (${uid})`);
  } catch (e) {
    if (e.code !== 'auth/user-not-found') throw e;
    const u = await auth.createUser({ email, password, displayName: name, emailVerified: true });
    uid = u.uid;
    console.log(`• auth: created ${email} (${uid})`);
  }
  await db.collection('users').doc(uid).set(
    { email, name, photoUrl: null, role: 'admin' },
    { merge: true }
  );
  console.log(`• firestore: users/${uid} role=admin`);
  console.log(`\n✓ Admin ready on ${sa.project_id}:  ${email}`);
  process.exit(0);
})().catch((e) => { console.error('✗ Failed:', e.message); process.exit(1); });
