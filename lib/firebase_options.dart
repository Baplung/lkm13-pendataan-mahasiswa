// ============================================================================
// Konfigurasi Firebase untuk aplikasi ini.
//
// Dibuat dengan `flutterfire configure` pada proyek Firebase:
//   lkm13-pendataan-240605110099
// Platform yang dikonfigurasi: Android dan Web.
//
// File ini hanya berisi konfigurasi publik aplikasi (bukan Service Account
// Key). Kunci admin tetap disimpan di luar proyek.
// ============================================================================

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Platform ini belum dikonfigurasi. Jalankan flutterfire configure '
          'dan pilih platform yang akan dipakai (Android dan Web).',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB-jaV9Utc-xLCdsmpilDWSKUIBwP024g0',
    appId: '1:385366147841:web:98747ae49ddd95d03d9100',
    messagingSenderId: '385366147841',
    projectId: 'lkm13-pendataan-240605110099',
    authDomain: 'lkm13-pendataan-240605110099.firebaseapp.com',
    storageBucket: 'lkm13-pendataan-240605110099.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAF5l_-Gi8pHTcSvlYns6-Huo-BO6MP5SU',
    appId: '1:385366147841:android:4b12946c37c75c863d9100',
    messagingSenderId: '385366147841',
    projectId: 'lkm13-pendataan-240605110099',
    storageBucket: 'lkm13-pendataan-240605110099.firebasestorage.app',
  );
}
