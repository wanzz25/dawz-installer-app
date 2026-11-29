'use strict';
// Kirim email OTP. Pilih salah satu lewat environment:
//   A) BREVO_API_KEY  -> API HTTP Brevo (disarankan di Vercel, tidak butuh port SMTP)
//   B) SMTP_HOST + SMTP_USER + SMTP_PASS -> SMTP biasa (Gmail App Password, Brevo SMTP, dll)
const axios = require('axios');

const env = process.env;
const FROM_EMAIL = (env.MAIL_FROM || env.SMTP_USER || '').trim();
const FROM_NAME = (env.MAIL_FROM_NAME || 'Wanz Api').trim();
const useBrevo = !!env.BREVO_API_KEY;
const useSmtp = !useBrevo && !!(env.SMTP_HOST && env.SMTP_USER && env.SMTP_PASS);

const ready = !!FROM_EMAIL && (useBrevo || useSmtp);
const provider = useBrevo ? 'brevo' : useSmtp ? 'smtp' : 'none';

let transport = null;
function getTransport() {
  if (!transport) {
    const nodemailer = require('nodemailer');
    const port = parseInt(env.SMTP_PORT, 10) || 465;
    transport = nodemailer.createTransport({
      host: env.SMTP_HOST, port, secure: port === 465,
      auth: { user: env.SMTP_USER, pass: env.SMTP_PASS },
      connectionTimeout: 10000, socketTimeout: 15000
    });
  }
  return transport;
}

const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// Email sengaja dibuat sederhana: tabel + gaya inline, tanpa gambar, tanpa tautan, tanpa skrip.
// Pola ini yang paling mungkin masuk Kotak Masuk utama (bukan Promosi/Spam) dan tampil sama di semua aplikasi email.
function buildOtpEmail(name, code, minutes, purpose) {
  const reset = purpose === 'reset';
  const n = esc(name), c = esc(code), brand = esc(FROM_NAME);
  const F = "font-family:-apple-system,'Segoe UI',Roboto,Helvetica,Arial,sans-serif";
  const subject = `${code} adalah kode verifikasi ${FROM_NAME}`;
  const preheader = `Kode verifikasimu ${code}. Berlaku ${minutes} menit.`;
  const stripe = ['#ff5c8a', '#ff9f43', '#ffd23f', '#22d3ee', '#8b6cff']
    .map(col => `<td width="20%" height="6" bgcolor="${col}" style="background:${col};font-size:0;line-height:0">&nbsp;</td>`).join('');
  const html = `<!doctype html>
<html lang="id"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light dark"><meta name="supported-color-schemes" content="light dark"><title>${esc(subject)}</title></head>
<body style="margin:0;padding:0;background:#0b0b14;${F}">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#0b0b14;font-size:1px;line-height:1px">${esc(preheader)}&#8199;&#847;&#8199;&#847;&#8199;&#847;&#8199;&#847;</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#0b0b14" style="background:#0b0b14"><tr><td align="center" style="padding:28px 14px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:480px;background:#15152e;border:1px solid #2c2c5a;border-radius:20px;overflow:hidden">
<tr><td style="padding:0"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>${stripe}</tr></table></td></tr>
<tr><td style="padding:30px 28px 6px;${F}">
<div style="font-family:'Courier New',monospace;font-size:13px;letter-spacing:3px;color:#ff8fb1;font-weight:700">${brand.toUpperCase()} // API</div>
<h1 style="margin:14px 0 8px;font-size:26px;line-height:1.2;color:#ffffff;font-weight:800;${F}">Kode verifikasi kamu</h1>
<p style="margin:0;font-size:15px;line-height:1.6;color:#b9b9dc;${F}">Halo ${n}, masukkan kode di bawah untuk ${reset ? 'mengatur ulang password akunmu' : 'menyelesaikan pendaftaranmu'}.</p>
</td></tr>
<tr><td style="padding:22px 28px 8px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr><td align="center" bgcolor="#0d0d22" style="background:#0d0d22;border:2px solid #6d5efc;border-radius:16px;padding:20px 8px">
<span style="font-family:'Courier New',Consolas,monospace;font-size:40px;line-height:1.1;font-weight:800;letter-spacing:10px;color:#ffffff;padding-left:10px">${c}</span>
</td></tr></table>
</td></tr>
<tr><td align="center" style="padding:14px 28px 4px">
<span style="display:inline-block;background:#3a2142;color:#ffc27a;border-radius:99px;padding:6px 14px;font-size:13px;font-weight:700;${F}">Berlaku ${minutes} menit</span>
</td></tr>
<tr><td style="padding:20px 28px 28px">
<p style="margin:0 0 10px;font-size:14px;line-height:1.6;color:#b9b9dc;${F}"><b style="color:#ffffff">Jangan bagikan kode ini ke siapa pun</b>, termasuk yang mengaku sebagai admin ${brand}.</p>
<p style="margin:0;font-size:12.5px;line-height:1.6;color:#8484ad;${F}">${reset ? 'Kamu menerima email ini karena ada permintaan atur ulang password. Bukan kamu? Abaikan saja, password lamamu tetap aman.' : 'Kamu menerima email ini karena alamat ini dipakai untuk mendaftar. Merasa tidak mendaftar? Abaikan saja, tidak ada yang berubah di akunmu.'}</p>
</td></tr>
</table>
<p style="margin:16px 0 0;font-size:12px;color:#6b6b94;${F}">${brand} &middot; pesan otomatis, tidak perlu dibalas</p>
</td></tr></table>
</body></html>`;
  const text = `${FROM_NAME} - kode verifikasi\n\nHalo ${name}, kode verifikasimu${reset ? ' (atur ulang password)' : ''}:\n\n    ${code}\n\nBerlaku ${minutes} menit.\nJangan bagikan kode ini ke siapa pun, termasuk yang mengaku admin ${FROM_NAME}.\n\n${reset ? 'Bukan kamu yang meminta? Abaikan email ini.' : 'Merasa tidak mendaftar? Abaikan email ini.'}`;
  return { subject, html, text };
}

// Header standar untuk email otomatis (RFC 3834): mengurangi balasan otomatis dan dikenali sebagai transaksional
const AUTO_HEADERS = { 'Auto-Submitted': 'auto-generated', 'X-Auto-Response-Suppress': 'All' };

async function sendOtp(to, name, code, minutes, purpose) {
  if (!ready) throw new Error('Pengiriman email belum dikonfigurasi');
  const { subject, html, text } = buildOtpEmail(name, code, minutes, purpose);

  if (useBrevo) {
    const r = await axios.post('https://api.brevo.com/v3/smtp/email', {
      sender: { name: FROM_NAME, email: FROM_EMAIL },
      replyTo: { name: FROM_NAME, email: FROM_EMAIL },
      to: [{ email: to }],
      subject, htmlContent: html, textContent: text, headers: AUTO_HEADERS
    }, { headers: { 'api-key': env.BREVO_API_KEY, 'Content-Type': 'application/json' }, timeout: 10000, validateStatus: () => true });
    if (r.status < 200 || r.status >= 300) throw new Error('Brevo ' + r.status + ': ' + JSON.stringify(r.data).slice(0, 200));
    return;
  }
  await getTransport().sendMail({ from: `"${FROM_NAME}" <${FROM_EMAIL}>`, replyTo: FROM_EMAIL, to, subject, text, html, headers: AUTO_HEADERS });
}

module.exports = { ready, provider, sendOtp, buildOtpEmail };
