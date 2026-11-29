'use strict';
// Modul OTP email mandiri (diambil dari Wanz Api Hub: core/auth.js + core/store.js + core/mailer.js).
// Aturan sama: kode 6 digit, berlaku 10 menit, salah maks 5x, kirim email maks 4x per permintaan, jeda kirim ulang 60 dtk.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const axios = require('axios');
const mailer = require('./mailer');

const CFG = { ttl: 600, resendGap: 60, maxTries: 5, maxSends: 4 };
const SECRET = process.env.OTP_SECRET || process.env.SESSION_SECRET;
if (!SECRET) throw new Error('OTP_SECRET belum diisi (lihat .env.otp)');

const EMAIL_RE = /^[^\s@]{1,64}@[^\s@]+\.[^\s@]{2,}$/;
const hmac = s => crypto.createHmac('sha256', SECRET).update(s).digest('base64url');
const sha = s => crypto.createHash('sha256').update(String(s)).digest();
const safeEqual = (a, b) => crypto.timingSafeEqual(sha(a), sha(b));
const newCode = () => String(crypto.randomInt(0, 1000000)).padStart(6, '0');
const otpHash = (email, code) => hmac('otp:' + email + ':' + code);
const ttlLeft = p => Math.max(1, Math.ceil((p.exp - Date.now()) / 1000));

class OtpError extends Error {
  constructor(status, message, extra) { super(message); this.status = status; this.extra = extra || {}; }
}

// ---------- penyimpanan: Upstash Redis (disarankan) atau memori (hilang saat restart, tidak cocok untuk Vercel) ----------
const UP_URL = (process.env.UPSTASH_REDIS_REST_URL || process.env.KV_REST_API_URL || '').replace(/\/$/, '');
const UP_TOKEN = process.env.UPSTASH_REDIS_REST_TOKEN || process.env.KV_REST_API_TOKEN || '';
const useRedis = !!(UP_URL && UP_TOKEN);
const pipe = async cmds => {
  const r = await axios.post(UP_URL + '/pipeline', cmds, { headers: { Authorization: 'Bearer ' + UP_TOKEN }, timeout: 8000 });
  return r.data.map(x => { if (x.error) throw new Error(x.error); return x.result; });
};
const mem = new Map();
const store = useRedis ? {
  async get(email) { const v = (await pipe([['GET', 'otp:' + email]]))[0]; return v ? JSON.parse(v) : null; },
  async set(email, rec, ttl) { await pipe([['SET', 'otp:' + email, JSON.stringify(rec), 'EX', String(ttl)], ['DEL', 'otptry:' + email]]); },
  async tries(email, ttl) { const r = await pipe([['INCR', 'otptry:' + email], ['EXPIRE', 'otptry:' + email, String(ttl)]]); return Number(r[0]); },
  async del(email) { await pipe([['DEL', 'otp:' + email], ['DEL', 'otptry:' + email]]); }
} : {
  async get(email) { const e = mem.get(email); if (!e) return null; if (e.rec.exp < Date.now()) { mem.delete(email); return null; } return e.rec; },
  async set(email, rec) { mem.set(email, { rec, tries: 0 }); },
  async tries(email) { const e = mem.get(email); if (!e) return 99; return ++e.tries; },
  async del(email) { mem.delete(email); }
};

// ---------- API programatik ----------
// sendOtp: kirim kode baru. `data` = data apa pun yang mau dibawa sampai verifikasi sukses (mis. passHash, nama, dll).
async function sendOtp(emailRaw, name, data) {
  const email = String(emailRaw || '').trim().toLowerCase();
  name = String(name || 'Pengguna').replace(/\s+/g, ' ').trim().slice(0, 40) || 'Pengguna';
  if (email.length > 100 || !EMAIL_RE.test(email)) throw new OtpError(400, 'Format email tidak valid');
  if (!mailer.ready) throw new OtpError(503, 'Pengiriman email belum dikonfigurasi di server');

  const old = await store.get(email);
  const now = Date.now();
  if (old && now - old.lastSent < CFG.resendGap * 1000) {
    const wait = Math.ceil((CFG.resendGap * 1000 - (now - old.lastSent)) / 1000);
    throw new OtpError(429, `Tunggu ${wait} detik sebelum minta kode lagi`, { resendIn: wait });
  }
  if (old && old.sends >= CFG.maxSends) throw new OtpError(429, 'Batas pengiriman kode tercapai, coba lagi beberapa menit lagi');

  const code = newCode();
  const rec = { name, email, data: data === undefined ? (old && old.data) : data, codeHash: otpHash(email, code),
    sends: old ? old.sends + 1 : 1, lastSent: now, exp: now + CFG.ttl * 1000 };
  await store.set(email, rec, CFG.ttl);
  try {
    await mailer.sendOtp(email, name, code, CFG.ttl / 60, rec.data && rec.data.purpose);
  } catch (e) {
    console.error('[otp] kirim gagal:', e.message);
    if (old) await store.set(email, old, ttlLeft(old)); else await store.del(email);
    throw new OtpError(502, 'Gagal mengirim email kode. Coba lagi atau hubungi admin.');
  }
  return { email, expiresIn: CFG.ttl, resendIn: CFG.resendGap };
}

// verifyOtp: cek kode. Sukses -> mengembalikan { email, name, data } dan kode dihapus (sekali pakai).
async function verifyOtp(emailRaw, codeRaw) {
  const email = String(emailRaw || '').trim().toLowerCase();
  const code = String(codeRaw || '').replace(/\s/g, '');
  if (email.length > 100 || !/^\d{6}$/.test(code)) throw new OtpError(400, 'Kode harus 6 digit angka');
  const p = await store.get(email);
  if (!p || p.exp < Date.now()) throw new OtpError(400, 'Kode kedaluwarsa atau belum diminta. Silakan minta kode lagi.');
  const tries = await store.tries(email, ttlLeft(p)); // dihitung dulu sebelum dicocokkan
  if (tries > CFG.maxTries) { await store.del(email); throw new OtpError(429, 'Terlalu banyak salah input. Silakan minta kode lagi.'); }
  if (!safeEqual(otpHash(email, code), p.codeHash)) {
    const left = CFG.maxTries - tries;
    if (left <= 0) { await store.del(email); throw new OtpError(429, 'Terlalu banyak salah input. Silakan minta kode lagi.'); }
    throw new OtpError(401, `Kode salah. Sisa percobaan: ${left}`);
  }
  await store.del(email);
  return { email: p.email, name: p.name, data: p.data };
}

// resendOtp: kirim ulang untuk permintaan yang sedang menunggu (data lama dibawa).
async function resendOtp(emailRaw) {
  const email = String(emailRaw || '').trim().toLowerCase();
  const p = email.length <= 100 ? await store.get(email) : null;
  if (!p) throw new OtpError(400, 'Tidak ada permintaan yang menunggu. Silakan minta kode lagi.');
  return sendOtp(email, p.name, p.data);
}

// ---------- router Express siap pakai ----------
// opts.onVerified(result, req, res): dipanggil setelah kode benar (buat akun, login, dsb). Wajib kirim respons sendiri.
function createRouter(opts) {
  opts = opts || {};
  const express = require('express');
  const rateLimit = require('express-rate-limit');
  const r = express.Router();
  const strict = (max, windowMs) => rateLimit({ windowMs, max, standardHeaders: true, legacyHeaders: false,
    validate: { trustProxy: false }, message: { status: false, error: 'Terlalu banyak percobaan, coba lagi nanti.' } });
  const wrap = fn => async (req, res) => {
    try { await fn(req, res); }
    catch (e) {
      if (e instanceof OtpError) return res.status(e.status).json(Object.assign({ status: false, error: e.message }, e.extra));
      console.error('[otp]', e.message);
      if (!res.headersSent) res.status(500).json({ status: false, error: 'Terjadi kesalahan server' });
    }
  };
  r.post('/otp/send', strict(5, 3600e3), wrap(async (req, res) => {
    const b = req.body || {};
    res.setHeader('Cache-Control', 'no-store');
    res.json(Object.assign({ status: true }, await sendOtp(b.email, b.name)));
  }));
  r.post('/otp/resend', strict(6, 600e3), wrap(async (req, res) => {
    res.json(Object.assign({ status: true }, await resendOtp((req.body || {}).email)));
  }));
  r.post('/otp/verify', strict(15, 600e3), wrap(async (req, res) => {
    const b = req.body || {};
    const result = await verifyOtp(b.email, b.code);
    if (typeof opts.onVerified === 'function') return opts.onVerified(result, req, res);
    res.json({ status: true, verified: true, email: result.email, name: result.name });
  }));
  return r;
}

module.exports = { sendOtp, verifyOtp, resendOtp, createRouter, OtpError, mailer, CFG, storeMode: useRedis ? 'redis' : 'memory' };
