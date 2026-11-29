# DAWZ Installer (Flutter, Android) — APK privat

Aplikasi Android untuk memakai backend **dawz-installer-web** (Vercel). Job install/uninstall jalan di VPS,
status & log tersimpan di HP.

## Akun (daftar + OTP Gmail)
Aplikasi sekarang memakai akun: **daftar** (username, Gmail, password) -> kode OTP 6 digit dikirim ke Gmail -> setelah
benar, langsung **otomatis masuk**. Kalau keluar tidak sengaja, **masuk** lagi pakai **username atau Gmail + password**
(wajib). Ada **Lupa password** (OTP ke Gmail). Riwayat & isian form dipisah per akun di HP.

Email dikirim oleh server akun di folder `auth-server/` (OTP kit milikmu, SMTP Gmail ada di `auth-server/.env.otp`).
HP tidak menyimpan password SMTP; app hanya bicara ke server akun. Lihat `auth-server/README.md`.

## Isi sekali sebelum build
Buka `lib/api.dart`, isi di bagian atas:

```dart
const String kServer = 'namaproject.vercel.app';          // server installer (Vercel)
const String kAdminPassword = 'ADMIN_PASSWORD dari .env';  // dipakai diam-diam, tidak ada layar login-nya
const String kAuthServer = 'https://auth.domainkamu.com';  // server akun (auth-server) atau 'http://IP:PORT'
```
Kalau dikosongkan, alamat/password bisa diisi lewat ikon pengaturan di layar masuk atau menu profil -> Server.

## Halaman
- **Menu** — semua installer (Install ALL / Panel / Wings, Uninstall, Protect, Node, Wings, Tema)
- **Proses** — semua job yang sedang jalan + log langsung; bisa banyak installer sekaligus
- **Panel** — panel yang sudah terpasang lewat app + data login, tombol Cek Wings / Uninstall
- **Riwayat** — semua install/uninstall beserta log, bisa dibuka kapan saja (filter Semua/Berjalan/Selesai/Gagal)
- **Profil** (ketuk avatar) — lihat akun, pengaturan Server, Keluar
- **Subdomain** — buat/hapus A record Cloudflare

## Latar belakang
- Job tetap berjalan di VPS walau app ditutup/di-reload; saat app dibuka lagi, pemantauan otomatis lanjut.
- Layanan latar belakang Android (notifikasi "DAWZ Installer") **hanya menyala selama ada job berjalan**
  dan mati sendiri begitu semuanya selesai. Pengaman: berhenti otomatis setelah 4 jam.
- Tidak ada job berjalan = tidak ada timer, tidak ada layanan, tidak ada notifikasi.

## Build APK
- **Builder/CI apa pun**: `flutter pub get && flutter build apk --release`
- **GitHub Actions**: upload ke repo → tab Actions → *Build APK* → Run workflow → unduh `dawz-installer-apk` di Artifacts.

Catatan: folder android ditulis tanpa Flutter SDK (AGP 8.11.1, Gradle 8.14, Kotlin 2.2.20). Kalau build gagal, kirim log error lengkapnya.
