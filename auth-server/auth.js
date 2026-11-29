'use strict';
// Akun DAWZ: daftar (Gmail + OTP), masuk (username/Gmail + password), lupa password (OTP), sesi.
// OTP & email memakai otp.js / mailer.js dari otp-kit. Data akun disimpan di data/db.json (satu proses).
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { promisify } = require('util');
const otp = require('./otp');
const { OtpError } = otp;
const scrypt = promisify(crypto.scrypt);

const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');
const SESSION_MS = (Number(process.env.SESSION_DAYS) || 90) * 86400e3;
const MAX_FAILS = 8;
const LOCK_MS = 15 * 60e3;
const MAIL_CAP = Number(process.env.MAIL_HOURLY_CAP) || 40;
const MAX_SESSIONS = 10;

const USER_RE = /^[a-z0-9_.]{3,20}$/;
const EMAIL_RE = /^[^\s@]{1,64}@[^\s@]+\.[^\s@]{2,}$/;
const RESERVED = new Set(['admin', 'root', 'support', 'system', 'dawz', 'owner', 'administrator']);

// ---------------------------------------------------------------- penyimpanan (JSON, tulis atomik)
let db = { users: {}, sessions: {} };
function loadDb() {
  try {
    const j = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
    db = { users: j.users || {}, sessions: j.sessions || {} };
  } catch (e) {
    if (e.code === 'ENOENT') return;
    // JANGAN lanjut dengan db kosong: itu akan menimpa data akun yang ada.
    console.error('[auth] data/db.json tidak bisa dibaca:', e.message);
    throw e;
  }
}
loadDb();

let saving = Promise.resolve();
function save() {
  saving = saving.then(async () => {
    const now = Date.now();
    for (const k of Object.keys(db.sessions)) if (db.sessions[k].exp < now) delete db.sessions[k];
    await fs.promises.mkdir(DATA_DIR, { recursive: true });
    const tmp = DB_FILE + '.tmp';
    await fs.promises.writeFile(tmp, JSON.stringify(db), { mode: 0o600 });
    await fs.promises.rename(tmp, DB_FILE);
  }).catch(e => console.error('[auth] gagal menyimpan db:', e.message));
  return saving;
}

// ---------------------------------------------------------------- util
const canonEmail = e => {
  e = String(e || '').trim().toLowerCase();
  const at = e.lastIndexOf('@');
  if (at < 0) return e;
  const l = e.slice(0, at), d = e.slice(at + 1);
  // Gmail: titik dan +alias menuju kotak masuk yang sama -> dianggap satu email
  return (d === 'gmail.com' || d === 'googlemail.com') ? l.split('+')[0].replace(/\./g, '') + '@gmail.com' : e;
};
const sha = s => crypto.createHash('sha256').update(String(s)).digest('hex');
const pub = u => ({ username: u.username, email: u.email });
const findByName = n => Object.values(db.users).find(u => u.username === n) || null;
const findByMail = e => { const c = canonEmail(e); return Object.values(db.users).find(u => canonEmail(u.email) === c) || null; };

function vUser(v) {
  const u = String(v || '').trim().toLowerCase();
  if (!USER_RE.test(u)) throw new OtpError(400, 'Username 3-20 karakter: huruf kecil, angka, titik, atau garis bawah');
  if (RESERVED.has(u)) throw new OtpError(400, 'Username ini tidak tersedia');
  return u;
}
function vMail(v) {
  const e = String(v || '').trim().toLowerCase();
  if (e.length > 100 || !EMAIL_RE.test(e)) throw new OtpError(400, 'Format email tidak valid');
  return e;
}
function vPass(v) {
  const p = String(v == null ? '' : v);
  if (p.length < 8) throw new OtpError(400, 'Password minimal 8 karakter');
  if (p.length > 128) throw new OtpError(400, 'Password maksimal 128 karakter');
  return p;
}

// ---------------------------------------------------------------- password (scrypt bawaan Node)
async function hashPw(pw) {
  const salt = crypto.randomBytes(16);
  const h = await scrypt(pw, salt, 64);
  return 's1$' + salt.toString('base64') + '$' + h.toString('base64');
}
async function checkPw(pw, stored) {
  const [v, s, h] = String(stored || '').split('$');
  if (v !== 's1' || !s || !h) return false;
  const want = Buffer.from(h, 'base64');
  const got = await scrypt(pw, Buffer.from(s, 'base64'), want.length);
  return crypto.timingSafeEqual(got, want);
}
let dummyHash = null;
async function dummyCheck(pw) { dummyHash = dummyHash || await hashPw('dummy-password'); await checkPw(pw, dummyHash); }

// ---------------------------------------------------------------- sesi
async function newSession(uid) {
  const token = crypto.randomBytes(32).toString('base64url');
  db.sessions[sha(token)] = { uid, at: Date.now(), exp: Date.now() + SESSION_MS };
  const mine = Object.entries(db.sessions).filter(([, s]) => s.uid === uid).sort((a, b) => a[1].at - b[1].at);
  while (mine.length > MAX_SESSIONS) delete db.sessions[mine.shift()[0]];
  await save();
  return token;
}
function sessionUser(token) {
  const s = db.sessions[sha(token || '')];
  if (!s || s.exp < Date.now()) return null;
  return db.users[s.uid] || null;
}

// ---------------------------------------------------------------- pengaman kuota email
let mailLog = [];
function mailGate() {
  const now = Date.now();
  mailLog = mailLog.filter(t => now - t < 3600e3);
  if (mailLog.length >= MAIL_CAP) throw new OtpError(429, 'Pengiriman email sedang dibatasi. Coba lagi beberapa menit lagi.');
  mailLog.push(now);
}
const sendCode = (email, name, data) => { mailGate(); return otp.sendOtp(email, name, data); };

// ---------------------------------------------------------------- logika akun
async function register(b) {
  const username = vUser(b.username), email = vMail(b.email), password = vPass(b.password);
  if (password.toLowerCase() === username) throw new OtpError(400, 'Password tidak boleh sama dengan username');
  if (findByName(username)) throw new OtpError(409, 'Username sudah dipakai');
  if (findByMail(email)) throw new OtpError(409, 'Email sudah terdaftar. Silakan masuk.');
  const passHash = await hashPw(password);
  return sendCode(email, username, { purpose: 'register', username, passHash });
}

async function verify(b) {
  const r = await otp.verifyOtp(vMail(b.email), b.code);
  const d = r.data || {};
  if (d.purpose !== 'register') throw new OtpError(400, 'Kode ini bukan untuk pendaftaran');
  if (findByName(d.username) || findByMail(r.email)) throw new OtpError(409, 'Username atau email sudah dipakai. Silakan daftar ulang.');
  const u = { id: crypto.randomUUID(), username: d.username, email: r.email, passHash: d.passHash, createdAt: Date.now(), fails: 0, lockUntil: 0 };
  db.users[u.id] = u;
  return { token: await newSession(u.id), user: pub(u) };
}

async function login(b) {
  const id = String(b.id || '').trim().toLowerCase();
  const pw = String(b.password == null ? '' : b.password);
  if (!id || !pw || id.length > 100 || pw.length > 128) throw new OtpError(400, 'Isi username/Gmail dan password');
  const u = id.includes('@') ? findByMail(id) : findByName(id);
  if (!u) { await dummyCheck(pw); throw new OtpError(401, 'Username/Gmail atau password salah'); }
  if (u.lockUntil > Date.now()) {
    const m = Math.ceil((u.lockUntil - Date.now()) / 60e3);
    throw new OtpError(429, `Terlalu banyak percobaan salah. Coba lagi ${m} menit lagi`);
  }
  if (!(await checkPw(pw, u.passHash))) {
    u.fails = (u.fails || 0) + 1;
    if (u.fails >= MAX_FAILS) { u.lockUntil = Date.now() + LOCK_MS; u.fails = 0; }
    await save();
    throw new OtpError(401, 'Username/Gmail atau password salah');
  }
  u.fails = 0; u.lockUntil = 0;
  return { token: await newSession(u.id), user: pub(u) };
}

// Lupa password: jawaban selalu sama supaya orang luar tidak bisa menebak email mana yang terdaftar.
async function forgot(b) {
  const email = vMail(b.email);
  const u = findByMail(email);
  if (u) {
    try { await sendCode(u.email, u.username, { purpose: 'reset', uid: u.id }); }
    catch (e) { console.error('[auth] kirim kode reset gagal:', e.message); }
  }
  return { email, expiresIn: otp.CFG.ttl, resendIn: otp.CFG.resendGap };
}

async function reset(b) {
  const password = vPass(b.password); // dicek dulu, sebelum kode dipakai
  const email = vMail(b.email);
  const u0 = findByMail(email);
  const r = await otp.verifyOtp(u0 ? u0.email : email, b.code);
  const d = r.data || {};
  const u = d.purpose === 'reset' ? db.users[d.uid] : null;
  if (!u) throw new OtpError(400, 'Kode tidak valid untuk atur ulang password');
  u.passHash = await hashPw(password);
  u.fails = 0; u.lockUntil = 0;
  for (const k of Object.keys(db.sessions)) if (db.sessions[k].uid === u.id) delete db.sessions[k]; // keluarkan semua perangkat lama
  return { token: await newSession(u.id), user: pub(u) };
}

async function resend(b) {
  const email = vMail(b.email);
  mailGate();
  try { return await otp.resendOtp(email); }
  catch (e) {
    if (e instanceof OtpError && e.status === 400) {
      const u = findByMail(email);
      if (u && u.email !== email) return otp.resendOtp(u.email);
    }
    throw e;
  }
}

async function logout(token) {
  if (db.sessions[sha(token || '')]) { delete db.sessions[sha(token)]; await save(); }
}

// ---------------------------------------------------------------- router Express
function createRouter() {
  const express = require('express');
  const rateLimit = require('express-rate-limit');
  const r = express.Router();
  const lim = (limit, windowMs) => rateLimit({ windowMs, limit, standardHeaders: true, legacyHeaders: false, validate: false,
    message: { status: false, error: 'Terlalu banyak percobaan, coba lagi nanti.' } });
  const wrap = fn => async (req, res) => {
    try {
      res.setHeader('Cache-Control', 'no-store');
      res.json(Object.assign({ status: true }, await fn(req, res)));
    } catch (e) {
      if (e instanceof OtpError) return res.status(e.status).json(Object.assign({ status: false, error: e.message }, e.extra));
      console.error('[auth]', e && e.stack || e);
      if (!res.headersSent) res.status(500).json({ status: false, error: 'Terjadi kesalahan server' });
    }
  };
  const bearer = req => { const m = /^Bearer (.+)$/.exec(req.get('authorization') || ''); return m ? m[1] : ''; };
  const body = req => (req.body && typeof req.body === 'object') ? req.body : {};

  r.post('/auth/register', lim(8, 3600e3), wrap(req => register(body(req))));
  r.post('/auth/verify', lim(20, 600e3), wrap(req => verify(body(req))));
  r.post('/auth/resend', lim(8, 600e3), wrap(req => resend(body(req))));
  r.post('/auth/login', lim(20, 600e3), wrap(req => login(body(req))));
  r.post('/auth/forgot', lim(6, 3600e3), wrap(req => forgot(body(req))));
  r.post('/auth/reset', lim(20, 600e3), wrap(req => reset(body(req))));
  r.all('/auth/me', lim(120, 600e3), wrap(req => {
    const u = sessionUser(bearer(req));
    if (!u) throw new OtpError(401, 'Sesi berakhir, silakan masuk lagi');
    return { user: pub(u) };
  }));
  r.post('/auth/logout', lim(60, 600e3), wrap(async req => { await logout(bearer(req)); return {}; }));
  return r;
}

module.exports = { createRouter, core: { register, verify, login, forgot, reset, resend, logout, sessionUser, canonEmail, hashPw, checkPw }, _db: () => db };
