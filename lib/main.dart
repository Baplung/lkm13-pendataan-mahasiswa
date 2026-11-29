// LKM — Login & Hak Akses (Admin / User / Tamu)
// Sistem Pendataan Mahasiswa berbasis Flutter + Firebase
//
// Alur: Firebase Auth menerbitkan identitas (UID + custom claim `admin`),
// AuthGate memilih halaman sesuai peran, lalu Cloud Firestore Security Rules
// memeriksa ulang setiap permintaan baca/tulis di sisi server.
//
// File lib/firebase_options.dart dihasilkan oleh `flutterfire configure`.
// JANGAN menghapus file tersebut dan jangan menaruh kredensial admin di sini.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

/// Daftar prodi yang sah. Nilai ini juga ditulis pada Security Rules
/// (fungsi prodiSah), jadi bila daftar diubah, rules harus ikut diperbarui.
const List<String> kDaftarProdi = <String>[
  'Teknik Informatika',
  'Sistem Informasi',
  'Teknik Komputer',
  'Pendidikan Teknologi Informasi',
];

/// Dilempar saat transaksi menemukan NIM yang sudah terdaftar pada nim_unik.
class NimSudahDipakaiException implements Exception {
  const NimSudahDipakaiException();
  @override
  String toString() => 'NIM sudah terdaftar pada data lain';
}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const KampusDataApp());
}

class KampusDataApp extends StatelessWidget {
  const KampusDataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pendataan Mahasiswa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087F8C)),
      ),
      home: const AuthGate(),
    );
  }
}

/// Gerbang keputusan: siapa penggunanya, lalu halaman apa yang dibuka.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final user = snapshot.data;

        // Belum login sama sekali.
        if (user == null) return const LoginPage();

        // Tamu: Firebase menandai sesi anonim dengan isAnonymous == true.
        if (user.isAnonymous) return const GuestPage();

        // Member: peran ditentukan custom claim `admin` pada ID token.
        return FutureBuilder<IdTokenResult>(
          future: user.getIdTokenResult(true), // true = paksa ambil token baru
          builder: (context, tokenSnapshot) {
            if (!tokenSnapshot.hasData) {
              if (tokenSnapshot.hasError) {
                return ErrorPage(message: '${tokenSnapshot.error}');
              }
              return const Center(child: CircularProgressIndicator());
            }
            final isAdmin = tokenSnapshot.data!.claims?['admin'] == true;
            return isAdmin ? const AdminPage() : UserPage(uid: user.uid);
          },
        );
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool register = false;
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      if (register) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(context, 'Autentikasi gagal: ${e.code}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> masukSebagaiTamu() async {
    setState(() => busy = true);
    try {
      await FirebaseAuth.instance.signInAnonymously();
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(context, 'Login tamu gagal: ${e.code}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sistem Pendataan Mahasiswa')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.school, size: 72),
                  const SizedBox(height: 12),
                  Text(
                    register ? 'Daftar Mahasiswa' : 'Masuk Akun',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: email,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Masukkan alamat email yang valid'
                        : null,
                  ),
                  TextFormField(
                    controller: password,
                    decoration: const InputDecoration(labelText: 'Kata sandi'),
                    obscureText: true,
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Minimal 6 karakter'
                        : null,
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(register ? 'Daftar' : 'Login'),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() => register = !register),
                    child: Text(register
                        ? 'Sudah punya akun? Login'
                        : 'Belum punya akun? Daftar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : masukSebagaiTamu,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Masuk sebagai Tamu'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tamu anonim: hanya boleh melihat informasi umum, tanpa akses koleksi mahasiswa.
class GuestPage extends StatelessWidget {
  const GuestPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tamu — Informasi Umum'),
        actions: [
          IconButton(
            onPressed: () => konfirmasiKeluar(context),
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
          ),
        ],
      ),
      body: const Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Selamat datang!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text('Ini adalah halaman informasi umum untuk tamu. '
                'Tamu tidak dapat melihat atau mengubah data pribadi mahasiswa.'),
            SizedBox(height: 10),
            Text('Silakan keluar, kemudian daftar/login untuk mengisi data '
                'sendiri.'),
          ],
        ),
      ),
    );
  }
}

/// Mahasiswa terdaftar: hanya membaca/mengubah dokumen mahasiswa/{UID miliknya}.
class UserPage extends StatelessWidget {
  final String uid;
  const UserPage({required this.uid, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mahasiswa Terdaftar'),
        actions: [
          IconButton(
            onPressed: () => konfirmasiKeluar(context),
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('mahasiswa')
            .doc(uid)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return ErrorPage(message: '${snap.error}');
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!.data();

          // Dokumen belum ada: tampilkan tombol untuk mengisi profil sendiri.
          if (data == null) {
            return Center(
              child: FilledButton.icon(
                icon: const Icon(Icons.person_add),
                label: const Text('Isi Profil Mahasiswa'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MahasiswaForm(adminMode: false),
                  ),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Data saya',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
              ),
              const SizedBox(height: 12),
              Text('NIM: ${data['nim']}'),
              Text('Nama: ${data['nama']}'),
              Text('Program Studi: ${data['prodi']}'),
              Text('Angkatan: ${data['angkatan']}'),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.edit),
                label: const Text('Edit Data Saya'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MahasiswaForm(
                      adminMode: false,
                      studentId: uid,
                      initial: data,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                  'Akun mahasiswa tidak boleh melihat data mahasiswa lain.'),
            ],
          );
        },
      ),
    );
  }
}

/// Admin: daftar seluruh dokumen mahasiswa + tambah/ubah/hapus.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  Future<void> deleteDoc(BuildContext context, String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus data?'),
        content:
            const Text('Data mahasiswa ini akan dihapus dari Firestore.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await FirebaseFirestore.instance
          .collection('mahasiswa')
          .doc(id)
          .delete();
      if (context.mounted) showMessage(context, 'Data berhasil dihapus');
    } on FirebaseException catch (e) {
      if (context.mounted) showMessage(context, 'Gagal: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin — Data Mahasiswa'),
        actions: [
          IconButton(
            onPressed: () => konfirmasiKeluar(context),
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const MahasiswaForm(adminMode: true),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('mahasiswa')
            .orderBy('nama')
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return ErrorPage(message: '${snap.error}');
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('Belum ada data mahasiswa.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();
              return Card(
                child: ListTile(
                  title: Text('${data['nama']} — ${data['nim']}'),
                  subtitle: Text(
                      '${data['prodi']} • Angkatan ${data['angkatan']}'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MahasiswaForm(
                        adminMode: true,
                        studentId: doc.id,
                        initial: data,
                      ),
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Hapus',
                    onPressed: () => deleteDoc(context, doc.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Formulir create/update. `adminMode` membedakan entri arsip admin (ID otomatis,
/// ownerUid kosong) dari profil pribadi mahasiswa (ID = UID, ownerUid = UID).
class MahasiswaForm extends StatefulWidget {
  final bool adminMode;
  final String? studentId;
  final Map<String, dynamic>? initial;
  const MahasiswaForm({
    required this.adminMode,
    this.studentId,
    this.initial,
    super.key,
  });

  @override
  State<MahasiswaForm> createState() => _MahasiswaFormState();
}

class _MahasiswaFormState extends State<MahasiswaForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController nim;
  late final TextEditingController nama;
  late final TextEditingController angkatan;
  String? prodi;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    nim = TextEditingController(text: widget.initial?['nim'] ?? '');
    nama = TextEditingController(text: widget.initial?['nama'] ?? '');
    angkatan = TextEditingController(
      text: widget.initial?['angkatan']?.toString() ?? '',
    );
    final prodiAwal = widget.initial?['prodi'] as String?;
    // Data lama di luar daftar tetap tetap bisa ditampilkan (mis. hasil impor).
    prodi = (prodiAwal != null && prodiAwal.isNotEmpty) ? prodiAwal : null;
  }

  @override
  void dispose() {
    nim.dispose();
    nama.dispose();
    angkatan.dispose();
    super.dispose();
  }

  List<String> get _pilihanProdi {
    if (prodi == null || kDaftarProdi.contains(prodi)) return kDaftarProdi;
    return [...kDaftarProdi, prodi!];
  }

  /// Membuat dokumen baru sambil mendaftarkan NIM pada koleksi nim_unik.
  ///
  /// Transaksi dipakai karena keunikan NIM tidak bisa diperiksa oleh Security
  /// Rules: aturan hanya melihat satu dokumen, tidak bisa menjalankan kueri.
  /// Dengan transaksi, pemeriksaan nim_unik dan penulisan profil terjadi
  /// sebagai satu kesatuan; bila NIM sudah ada, seluruh transaksi dibatalkan.
  Future<void> _buatDenganNimUnik({
    required String nimBaru,
    required Map<String, dynamic> data,
    required String uidPemilik,
    String? idDokumen,
  }) async {
    final db = FirebaseFirestore.instance;
    final indeks = db.collection('nim_unik').doc(nimBaru);
    final target = idDokumen == null
        ? db.collection('mahasiswa').doc()
        : db.collection('mahasiswa').doc(idDokumen);

    await db.runTransaction((tx) async {
      final snap = await tx.get(indeks);
      if (snap.exists) throw const NimSudahDipakaiException();
      tx.set(indeks, {'uid': uidPemilik, 'nama': data['nama']});
      tx.set(target, data);
    });
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => saving = true);
    final nimBaru = nim.text.trim();
    try {
      final collection =
          FirebaseFirestore.instance.collection('mahasiswa');
      final data = <String, dynamic>{
        'nim': nimBaru,
        'nama': nama.text.trim(),
        'prodi': prodi,
        'angkatan': int.parse(angkatan.text.trim()),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (widget.studentId != null) {
        // Update: NIM tidak dikirim ulang untuk akun mahasiswa karena Rules
        // mewajibkan request.resource.data.nim == resource.data.nim.
        await collection.doc(widget.studentId).update(data);
      } else if (widget.adminMode) {
        // Entri arsip admin: ID otomatis, tidak terikat akun tertentu.
        await _buatDenganNimUnik(
          nimBaru: nimBaru,
          idDokumen: null,
          uidPemilik: '',
          data: {
            ...data,
            'ownerUid': '',
            'createdAt': FieldValue.serverTimestamp(),
          },
        );
      } else {
        // Profil pribadi: ID dokumen = UID agar cocok dengan Security Rules.
        final uid = FirebaseAuth.instance.currentUser!.uid;
        await _buatDenganNimUnik(
          nimBaru: nimBaru,
          idDokumen: uid,
          uidPemilik: uid,
          data: {
            ...data,
            'ownerUid': uid,
            'createdAt': FieldValue.serverTimestamp(),
          },
        );
      }
      if (mounted) Navigator.pop(context);
    } on NimSudahDipakaiException {
      if (mounted) {
        showMessage(context, 'NIM $nimBaru sudah dipakai data mahasiswa lain.');
      }
    } on FirebaseException catch (e) {
      if (mounted) showMessage(context, 'Gagal menyimpan: ${e.code}');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.studentId == null
            ? 'Tambah Data Mahasiswa'
            : 'Edit Data Mahasiswa'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFormField(
                  controller: nim,
                  // NIM milik akun mahasiswa bersifat tetap setelah dibuat.
                  readOnly: !widget.adminMode && widget.studentId != null,
                  decoration: const InputDecoration(labelText: 'NIM'),
                  validator: (v) => (v == null ||
                          v.trim().length < 5 ||
                          v.trim().length > 20)
                      ? 'NIM harus 5–20 karakter'
                      : null,
                ),
                TextFormField(
                  controller: nama,
                  decoration:
                      const InputDecoration(labelText: 'Nama lengkap'),
                  validator: (v) => (v == null ||
                          v.trim().isEmpty ||
                          v.trim().length > 100)
                      ? 'Nama wajib, maksimal 100 karakter'
                      : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: prodi,
                  decoration:
                      const InputDecoration(labelText: 'Program studi'),
                  items: [
                    for (final p in _pilihanProdi)
                      DropdownMenuItem(value: p, child: Text(p)),
                  ],
                  onChanged: (v) => setState(() => prodi = v),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Pilih program studi' : null,
                ),
                TextFormField(
                  controller: angkatan,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Tahun angkatan'),
                  validator: (v) {
                    final value = int.tryParse(v ?? '');
                    if (value == null || value < 2000 || value > 2100) {
                      return 'Masukkan tahun 2000–2100';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: saving ? null : save,
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ErrorPage extends StatelessWidget {
  final String message;
  const ErrorPage({required this.message, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Terjadi kesalahan: $message'),
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

/// Latihan L9: logout selalu lewat dialog konfirmasi agar tidak tersentuh.
Future<void> konfirmasiKeluar(BuildContext context) async {
  final keluar = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Keluar dari akun?'),
      content: const Text('Sesi akan diakhiri dan kamu kembali ke halaman login.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Keluar'),
        ),
      ],
    ),
  );
  if (keluar == true) await FirebaseAuth.instance.signOut();
}
