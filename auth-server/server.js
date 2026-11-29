// Server akun DAWZ. Jalankan: node server.js  (atau: npm start)
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env.otp') }); // harus sebelum require otp/auth
const express = require('express');
const otp = require('./otp');
const auth = require('./auth');

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', Number(process.env.TRUST_PROXY) || 0);
app.use(express.json({ limit: '10kb' }));

app.get('/health', (req, res) => res.json({ status: true, service: 'dawz-auth', email: otp.mailer.provider, otpStore: otp.storeMode }));
app.use(auth.createRouter());

app.use((req, res) => res.status(404).json({ status: false, error: 'Not found' }));
app.use((err, req, res, next) => { // eslint-disable-line no-unused-vars
  if (err && err.type === 'entity.parse.failed') return res.status(400).json({ status: false, error: 'JSON tidak valid' });
  console.error('[server]', err && err.message);
  res.status(500).json({ status: false, error: 'Terjadi kesalahan server' });
});

const port = process.env.PORT || process.env.SERVER_PORT || 3000;
app.listen(port, '0.0.0.0', () =>
  console.log(`DAWZ auth siap di :${port} | email: ${otp.mailer.provider}${otp.mailer.ready ? '' : ' (BELUM dikonfigurasi)'} | otp: ${otp.storeMode}`));
