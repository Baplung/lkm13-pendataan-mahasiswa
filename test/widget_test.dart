// Uji asap (smoke test): memastikan widget inti aplikasi dapat dibangun tanpa
// membutuhkan koneksi Firebase. Pengujian Firebase dilakukan manual di perangkat.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lkm_pendataan_mahasiswa/main.dart';

void main() {
  testWidgets('Halaman login tampil saat pengguna belum masuk', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    expect(find.text('Masuk Akun'), findsOneWidget);
    expect(find.text('Masuk sebagai Tamu'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
