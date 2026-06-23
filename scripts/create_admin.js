/**
 * Creates ONE admin account (Firebase Auth + Firestore profile with role=admin).
 * Usage: node create_admin.js [email] [password] [name]
 * Defaults: admin@rrb.com / admin123 / "Admin"
 */
const admin = require('firebase-admin');
const sa = require('./serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const auth = admin.auth();
const db = admin.firestore();

const email = process.argv[2] || 'admin@rrb.com';
const password = process.argv[3] || 'admin123';
const name = process.argv[4] || 'Admin';

(async () => {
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
  console.log(`\n✓ Admin ready:  ${email}  /  ${password}`);
  process.exit(0);
})().catch((e) => { console.error('✗ Failed:', e.message); process.exit(1); });
