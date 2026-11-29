# DAWZ Auth Server (akun + OTP Gmail)

Dibangun di atas `otp.js` + `mailer.js` dari OTP Kit. Semua data SMTP milikmu sudah ada di `.env.otp`.

## Jalankan (Pterodactyl / VPS)
1. Upload folder ini, `npm install`, lalu `npm start` (atau set file utama `index.js` / `server.js`).
2. Port otomatis dari `SERVER_PORT`. Cek: buka `/health` -> `{"status":true,...}`.
3. Isi `kAuthServer` di `lib/api.dart` dengan alamat server ini. **Disarankan HTTPS** (domain + reverse proxy, lalu `TRUST_PROXY=1`),
   karena password dan OTP lewat jaringan. `http://IP:PORT` juga jalan (APK sudah mengizinkan), tapi tidak terenkripsi.
4. Data akun tersimpan di `data/db.json` (jangan dihapus; password disimpan sebagai hash scrypt). Backup folder `data/`.
5. Server harus satu proses (OTP tertunda disimpan di memori; hilang kalau restart, user tinggal minta kode lagi).

Di Vercel tidak cocok (disk read-only untuk `data/`). Pakai Pterodactyl/VPS.

## Endpoint
POST `/auth/register` `{username,email,password}` -> kirim OTP
POST `/auth/verify` `{email,code}` -> buat akun + token
POST `/auth/resend` `{email}` | POST `/auth/login` `{id,password}` (id = username atau Gmail)
POST `/auth/forgot` `{email}` | POST `/auth/reset` `{email,code,password}`
POST `/auth/me` | POST `/auth/logout` (header `Authorization: Bearer <token>`)

## Pengaman
- Kode 6 digit, 10 menit, salah maks 5x, kirim ulang jeda 60 dtk (aturan OTP Kit).
- Login salah 8x -> akun dikunci 15 menit. Pembatas per IP di tiap endpoint.
- Batas email OTP per jam (`MAIL_HOURLY_CAP`, default 40) supaya kuota Gmail aman.
- Gmail dengan titik / `+alias` dihitung satu email. Lupa password tidak membocorkan email mana yang terdaftar.
- Reset password mencabut semua sesi lama.
- Endpoint `/otp/*` bawaan kit **sengaja tidak dibuka**, supaya orang luar tidak bisa menyuruh Gmail-mu mengirim email sembarang.

## Keamanan file
`.env.otp` berisi App Password Gmail asli + OTP_SECRET. `.gitignore` sudah mengabaikannya; jangan di-commit ke repo publik.
Kalau pernah bocor, buat App Password baru di akun Gmail-nya dan ganti isi `SMTP_PASS`.

## Tes
`npm test` — menguji alur daftar, login, kunci akun, lupa/reset password (tanpa mengirim email sungguhan).
