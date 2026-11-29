// Uji Security Rules pada Firestore Emulator (lokal, tanpa proyek Firebase asli).
// Jalankan dari root proyek:
//   firebase emulators:exec --only firestore --project demo-lkm-mahasiswa "node test_rules/rules.test.js"
//
// Hasil tercetak di layar dan disimpan ke test_rules/hasil-uji-rules.txt
// sebagai bukti untuk laporan (lampiran).

const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-lkm-mahasiswa';
const ATURAN = fs.readFileSync(
  path.join(__dirname, '..', 'firestore.rules'),
  'utf8',
);

const baris = [];

function dataMahasiswa(ownerUid, nim, tambahan = {}) {
  return {
    ownerUid,
    nim,
    nama: 'Mahasiswa Uji',
    prodi: 'Teknik Informatika',
    angkatan: 2024,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...tambahan,
  };
}

async function uji(env, kode, skenario, harapan, fn) {
  let hasil;
  let detail = '';
  try {
    await fn();
    hasil = 'ALLOW';
  } catch (e) {
    hasil = 'DENY';
    detail = e.code || String(e.message || e).split('\n')[0];
  }
  const lulus = hasil === harapan;
  baris.push({ kode, skenario, harapan, hasil, lulus, detail });
  console.log(
    `${lulus ? 'PASS' : 'FAIL'}  ${kode}  ${harapan.padEnd(5)} -> ` +
      `${hasil.padEnd(5)}  ${skenario}`,
  );
}

async function main() {
  const [host, port] = (
    process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080'
  ).split(':');

  const env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host,
      port: Number(port),
      rules: ATURAN,
    },
  });

  // Data awal: profil milik mahasiswa B (uidB), ditulis tanpa aturan.
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(
      doc(ctx.firestore(), 'mahasiswa', 'uidB'),
      dataMahasiswa('uidB', '240501002'),
    );
  });

  // Tiga jenis sesi: tamu anonim, mahasiswa A, dan admin.
  const tamu = env
    .authenticatedContext('tamu01', {
      firebase: { sign_in_provider: 'anonymous' },
    })
    .firestore();
  const userA = env.authenticatedContext('uidA', {}).firestore();
  const admin = env.authenticatedContext('uidAdmin', { admin: true }).firestore();

  // --- Skenario wajib modul (T01 tidak menyentuh Firestore) ---
  await uji(env, 'T02', 'Tamu membaca mahasiswa/uidA', 'DENY', () =>
    getDoc(doc(tamu, 'mahasiswa', 'uidA')),
  );
  await uji(env, 'T03a', 'Tamu membuat dokumen mahasiswa', 'DENY', () =>
    setDoc(doc(tamu, 'mahasiswa', 'tamu01'), dataMahasiswa('tamu01', '240509999')),
  );
  await uji(env, 'T03b', 'Tamu mengubah dokumen mahasiswa', 'DENY', () =>
    updateDoc(doc(tamu, 'mahasiswa', 'uidB'), { nama: 'Diubah tamu' }),
  );
  await uji(env, 'T04', 'User A membuat profil mahasiswa/uidA', 'ALLOW', () =>
    setDoc(doc(userA, 'mahasiswa', 'uidA'), dataMahasiswa('uidA', '240501001')),
  );
  await uji(env, 'T05', 'User A membaca profilnya sendiri', 'ALLOW', () =>
    getDoc(doc(userA, 'mahasiswa', 'uidA')),
  );
  await uji(env, 'T06', 'User A membaca dokumen mahasiswa B', 'DENY', () =>
    getDoc(doc(userA, 'mahasiswa', 'uidB')),
  );
  await uji(env, 'T07', 'User A query seluruh koleksi mahasiswa', 'DENY', () =>
    getDocs(collection(userA, 'mahasiswa')),
  );
  await uji(env, 'T08a', 'User A mengubah NIM sendiri', 'DENY', () =>
    updateDoc(doc(userA, 'mahasiswa', 'uidA'), { nim: '999999' }),
  );
  await uji(env, 'T08b', 'User A mengubah ownerUid', 'DENY', () =>
    updateDoc(doc(userA, 'mahasiswa', 'uidA'), { ownerUid: 'uidB' }),
  );
  await uji(env, 'T08c', 'User A mengubah createdAt', 'DENY', () =>
    updateDoc(doc(userA, 'mahasiswa', 'uidA'), { createdAt: Timestamp.now() }),
  );
  await uji(env, 'T09', 'User A menghapus profilnya sendiri', 'DENY', () =>
    deleteDoc(doc(userA, 'mahasiswa', 'uidA')),
  );
  await uji(env, 'T10', 'Admin membaca seluruh koleksi', 'ALLOW', () =>
    getDocs(collection(admin, 'mahasiswa')),
  );
  await uji(env, 'T11a', 'Admin menambah entri arsip', 'ALLOW', () =>
    setDoc(doc(admin, 'mahasiswa', 'arsip1'), dataMahasiswa('', '240501003')),
  );
  await uji(env, 'T11b', 'Admin mengubah entri arsip', 'ALLOW', () =>
    updateDoc(doc(admin, 'mahasiswa', 'arsip1'), {
      nama: 'Nama Arsip Baru',
      updatedAt: serverTimestamp(),
    }),
  );
  await uji(env, 'T11c', 'Admin menghapus entri arsip', 'ALLOW', () =>
    deleteDoc(doc(admin, 'mahasiswa', 'arsip1')),
  );
  await uji(env, 'T12', 'User A menambah field admin=true', 'DENY', () =>
    setDoc(
      doc(userA, 'mahasiswa', 'uidA'),
      dataMahasiswa('uidA', '240501001', { admin: true }),
    ),
  );

  // --- Penguatan: daftar prodi di server ---
  await uji(env, 'P01', 'Prodi di luar daftar ditolak', 'DENY', () =>
    setDoc(doc(userA, 'mahasiswa', 'uidA'), dataMahasiswa('uidA', '240501001', { prodi: 'Hukum' })),
  );

  // --- Penguatan: indeks keunikan NIM ---
  await uji(env, 'P02', 'User A mendaftarkan NIM miliknya', 'ALLOW', () =>
    setDoc(doc(userA, 'nim_unik', '240501001'), {
      uid: 'uidA',
      nama: 'Mahasiswa Uji',
    }),
  );
  await uji(env, 'P03', 'User A mendaftarkan NIM atas nama UID lain', 'DENY', () =>
    setDoc(doc(userA, 'nim_unik', '240501009'), {
      uid: 'uidB',
      nama: 'Mahasiswa Uji',
    }),
  );

  await env.cleanup();

  const gagal = baris.filter((b) => !b.lulus);
  const ringkas = [
    'HASIL UJI SECURITY RULES (Firestore Emulator)',
    `Proyek emulator : ${PROJECT_ID}`,
    `Berkas aturan   : firestore.rules`,
    `Waktu           : ${new Date().toLocaleString('id-ID')}`,
    '',
    'Kode  Harapan  Hasil   Status  Skenario',
    ...baris.map(
      (b) =>
        `${b.kode.padEnd(5)} ${b.harapan.padEnd(8)} ${b.hasil.padEnd(7)} ` +
        `${(b.lulus ? 'PASS' : 'FAIL').padEnd(7)} ${b.skenario}` +
        (b.detail ? `  [${b.detail}]` : ''),
    ),
    '',
    `Total: ${baris.length} skenario, ${baris.length - gagal.length} sesuai, ` +
      `${gagal.length} tidak sesuai.`,
  ].join('\n');

  console.log('\n' + ringkas + '\n');
  fs.writeFileSync(path.join(__dirname, 'hasil-uji-rules.txt'), ringkas, 'utf8');

  if (gagal.length > 0) process.exitCode = 1;
}

main().catch((e) => {
  console.error('Gagal menjalankan uji:', e);
  process.exit(1);
});
