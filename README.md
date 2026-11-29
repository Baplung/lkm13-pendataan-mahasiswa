# LKM — Login & Hak Akses (Admin • User • Tamu)

Aplikasi pendataan mahasiswa: **Flutter + Firebase Authentication + Cloud Firestore +
Custom Claims + Security Rules**.

| Peran | Login | Hak di Firestore |
|---|---|---|
| Tamu (anonim) | `signInAnonymously()` | tidak ada akses ke koleksi `mahasiswa` |
| Mahasiswa | email + kata sandi | baca/ubah `mahasiswa/{UID miliknya}`, NIM tetap |
| Admin | email + kata sandi + claim `admin=true` | baca semua, tambah, ubah, hapus |

## Struktur file

```
lib/main.dart                 kode aplikasi (Lampiran A + L8 + L9 + penguatan)
lib/firebase_options.dart     TEMPLATE — diganti oleh flutterfire configure
firestore.rules               aturan keamanan
firebase.json                 konfigurasi Firebase CLI + emulator
firestore.indexes.json        daftar indeks (kosong)
tools/set_admin.js            penetapan claim admin (Node + Admin SDK)
test_rules/rules.test.js      uji Security Rules otomatis (19 skenario)
test_rules/hasil-uji-rules.txt  hasil uji terakhir
test/widget_test.dart         uji asap halaman login
```

## 1. Hubungkan ke Firebase (sudah dilakukan)

Proyek Firebase: **lkm13-pendataan-240605110099**
(`.firebaserc` sudah menunjuk ke proyek ini, `lib/firebase_options.dart` sudah terisi,
`android/app/google-services.json` sudah ada, database `(default)` sudah dibuat).

Bila perlu mengulang di komputer lain:

```powershell
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=lkm13-pendataan-240605110099 --platforms=android,web
```

Satu langkah yang masih manual: buka
**Authentication → Get started**, lalu aktifkan **Email/Password** dan **Anonymous**.
Alamatnya: `https://console.firebase.google.com/project/lkm13-pendataan-240605110099/authentication/providers`

## 2. Publikasikan Security Rules

Pilih salah satu:

```powershell
# A. lewat terminal (disarankan)
firebase use --add          # pilih proyek, beri alias "default"
firebase deploy --only firestore:rules
```

atau **B.** Firestore → Rules → tempel isi `firestore.rules` → Publish.

## 3. Jalankan aplikasi

```powershell
flutter pub get
flutter analyze
flutter run -d chrome       # atau emulator Android
```

`cloud_firestore` belum mendukung Windows desktop, jadi jangan `-d windows`.

## 4. Uji Security Rules tanpa proyek Firebase (opsional, butuh Java)

Emulator Firestore membutuhkan Java 11+. Di laptop ini bisa memakai JDK bawaan
Android Studio:

```powershell
$env:JAVA_HOME="D:\Android\Android Studio\jbr"
$env:PATH="$env:JAVA_HOME\bin;$env:PATH"

cd test_rules
npm install                 # sekali saja
cd ..
firebase emulators:exec --only firestore --project demo-lkm-mahasiswa "node test_rules/rules.test.js"
```

Hasil tercetak di layar dan disimpan ke `test_rules/hasil-uji-rules.txt`
(19 pemeriksaan: 12 kode uji modul + 3 penguatan).

## 5. Buat akun admin

```powershell
# 1) daftarkan akun admin lewat halaman "Daftar", catat UID-nya
# 2) Firebase Console → Project settings → Service accounts → Generate new private key
#    simpan di luar folder proyek, mis. C:\aman\serviceAccountKey.json

$env:GOOGLE_APPLICATION_CREDENTIALS="C:\aman\serviceAccountKey.json"
cd tools
npm init -y
npm install firebase-admin
node set_admin.js UID_AKUN_ADMIN true
```

Logout lalu login ulang sebagai admin agar token memuat claim baru.

> `serviceAccountKey.json` tidak boleh masuk repository, laporan, atau aplikasi.

## 6. Penguatan di luar modul dasar

1. **Daftar prodi diwhitelist di server.** `kDaftarProdi` di `lib/main.dart` dan
   fungsi `prodiSah()` di `firestore.rules` harus berisi daftar yang sama.
2. **NIM unik lewat transaksi.** Saat membuat profil, aplikasi menulis dokumen
   `nim_unik/{nim}` dan `mahasiswa/{uid}` dalam satu transaksi. Jika NIM sudah
   ada, transaksi dibatalkan dan muncul pesan "NIM sudah dipakai".
   *Batasan:* pemeriksaan ini berjalan di klien, jadi klien yang dimodifikasi
   masih bisa melewatinya. Produksi memerlukan Cloud Function/backend.

## 7. Bukti untuk laporan

| Kode | Skenario | Bukti |
|---|---|---|
| T01 | Tamu melihat halaman umum | screenshot `GuestPage` |
| T02–T12 | Kontrol akses | `test_rules/hasil-uji-rules.txt` + screenshot |

Screenshot antarmuka ditaruh di `LKM\LKM\Lampiran\LKM13` dengan nama
`G01.png` … `G07.png`, lalu dijalankan:

```powershell
python tools/sisipkan_screenshot.py
```
