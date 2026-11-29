// Jalankan HANYA pada mesin pengajar/admin; JANGAN masukkan kredensial ke Flutter.
// Set GOOGLE_APPLICATION_CREDENTIALS ke path file JSON service account privat.
// Contoh: node set_admin.js <FIREBASE_UID> true
//         node set_admin.js <FIREBASE_UID> false
const admin = require('firebase-admin');

const uid = process.argv[2];
const mode = process.argv[3];

if (!uid || !['true', 'false'].includes(mode)) {
  console.error('Pemakaian: node set_admin.js <UID> <true|false>');
  process.exit(1);
}

admin.initializeApp({ credential: admin.credential.applicationDefault() });

async function main() {
  const user = await admin.auth().getUser(uid);
  const claims = { ...(user.customClaims || {}), admin: mode === 'true' };
  await admin.auth().setCustomUserClaims(uid, claims);
  console.log(`Claim admin=${claims.admin} tersimpan untuk UID ${uid}.`);
  console.log('Pengguna harus logout/login atau menyegarkan ID token.');
}

main().catch((error) => {
  console.error('Gagal:', error.message);
  process.exit(1);
});
