// Uji logika akun tanpa mengirim email sungguhan:  npm test
process.env.OTP_SECRET = process.env.OTP_SECRET || 'test-secret';
process.env.DATA_DIR = require('fs').mkdtempSync(require('path').join(require('os').tmpdir(), 'dawz-auth-'));
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const otp = require('./otp');
const mailer = require('./mailer');
const auth = require('./auth');
const c = auth.core;

const sent = [];
mailer.ready = true;
mailer.sendOtp = async (to, name, code, minutes, purpose) => { sent.push({ to, name, code, purpose }); };
otp.CFG.resendGap = 0;

const fail = async (p, status, re) => {
  try { await p; } catch (e) { assert.strictEqual(e.status, status, `status ${e.status}: ${e.message}`); if (re) assert.match(e.message, re); return; }
  assert.fail('seharusnya gagal dengan status ' + status);
};
const last = () => sent[sent.length - 1];
let n = 0;
const t = async (name, fn) => { await fn(); console.log('ok', ++n, name); };

(async () => {
  let tok1;
  await t('daftar -> kode terkirim -> kode salah ditolak -> kode benar login otomatis', async () => {
    await c.register({ username: 'Wanzzz', email: 'Wan.Zzz@gmail.com', password: 'rahasia123' });
    assert.strictEqual(last().purpose, 'register');
    assert.strictEqual(last().to, 'wan.zzz@gmail.com');
    await fail(c.verify({ email: 'wan.zzz@gmail.com', code: '000000' === last().code ? '111111' : '000000' }), 401, /salah/);
    const r = await c.verify({ email: 'wan.zzz@gmail.com', code: last().code });
    assert.ok(r.token && r.user.username === 'wanzzz');
    tok1 = r.token;
    assert.strictEqual(c.sessionUser(tok1).username, 'wanzzz');
  });
  await t('kode sekali pakai', async () => { await fail(c.verify({ email: 'wan.zzz@gmail.com', code: last().code }), 400); });
  await t('username / email ganda ditolak (termasuk alias titik & +)', async () => {
    await fail(c.register({ username: 'wanzzz', email: 'x@gmail.com', password: 'rahasia123' }), 409, /Username/);
    await fail(c.register({ username: 'lain', email: 'wanzzz@gmail.com', password: 'rahasia123' }), 409, /Email/);
    await fail(c.register({ username: 'lain', email: 'wan.zzz+2@gmail.com', password: 'rahasia123' }), 409, /Email/);
  });
  await t('validasi input', async () => {
    await fail(c.register({ username: 'ab', email: 'a@b.co', password: 'rahasia123' }), 400);
    await fail(c.register({ username: 'admin', email: 'a@b.co', password: 'rahasia123' }), 400);
    await fail(c.register({ username: 'budi', email: 'bukan-email', password: 'rahasia123' }), 400);
    await fail(c.register({ username: 'budi', email: 'b@b.co', password: 'pendek' }), 400, /8/);
    await fail(c.register({ username: 'budibudi', email: 'b@b.co', password: 'budibudi' }), 400);
  });
  await t('login pakai username dan pakai Gmail (+ alias titik)', async () => {
    assert.ok((await c.login({ id: 'WANZZZ', password: 'rahasia123' })).token);
    assert.ok((await c.login({ id: 'wanzzz@gmail.com', password: 'rahasia123' })).token);
  });
  await t('password salah / kosong ditolak, user tak dikenal sama pesannya', async () => {
    await fail(c.login({ id: 'wanzzz', password: 'salah-salah' }), 401, /salah/);
    await fail(c.login({ id: 'tidakada', password: 'salah-salah' }), 401, /salah/);
    await fail(c.login({ id: 'wanzzz', password: '' }), 400);
  });
  await t('terkunci setelah 8 kali salah, benar pun ditolak selama kunci', async () => {
    const U = auth._db().users[Object.keys(auth._db().users)[0]];
    U.fails = 0; // hitungan salah dari uji sebelumnya tidak ikut
    for (let i = 0; i < 8; i++) await fail(c.login({ id: 'wanzzz', password: 'salah-salah' }), 401);
    await fail(c.login({ id: 'wanzzz', password: 'rahasia123' }), 429, /menit/);
    U.lockUntil = 0; // simulasi kunci habis
    assert.ok((await c.login({ id: 'wanzzz', password: 'rahasia123' })).token);
  });
  await t('lupa password email tak terdaftar: jawaban sama, tidak ada email terkirim', async () => {
    const before = sent.length;
    const r = await c.forgot({ email: 'orang@gmail.com' });
    assert.ok(r.resendIn >= 0);
    assert.strictEqual(sent.length, before);
  });
  await t('lupa password -> reset -> sesi lama dicabut, password baru berlaku', async () => {
    await c.forgot({ email: 'wanzzz@gmail.com' });
    assert.strictEqual(last().purpose, 'reset');
    assert.strictEqual(last().to, 'wan.zzz@gmail.com');
    await fail(c.reset({ email: 'wanzzz@gmail.com', code: last().code, password: 'pendek' }), 400); // kode tidak terpakai
    const r = await c.reset({ email: 'wanzzz@gmail.com', code: last().code, password: 'passwordBaru1' });
    assert.ok(r.token);
    assert.strictEqual(c.sessionUser(tok1), null);
    await fail(c.login({ id: 'wanzzz', password: 'rahasia123' }), 401);
    assert.ok((await c.login({ id: 'wanzzz', password: 'passwordBaru1' })).token);
  });
  await t('kode reset tidak bisa dipakai untuk /verify (daftar)', async () => {
    await c.forgot({ email: 'wanzzz@gmail.com' });
    await fail(c.verify({ email: 'wan.zzz@gmail.com', code: last().code }), 400, /bukan untuk pendaftaran/);
  });
  await t('kirim ulang kode pendaftaran', async () => {
    await c.register({ username: 'budi', email: 'budi@gmail.com', password: 'budi12345' });
    const first = last().code;
    await c.resend({ email: 'budi@gmail.com' });
    assert.notStrictEqual(last().code, first);
    const r = await c.verify({ email: 'budi@gmail.com', code: last().code });
    assert.strictEqual(r.user.username, 'budi');
  });
  await t('logout mencabut sesi', async () => {
    const r = await c.login({ id: 'budi', password: 'budi12345' });
    await c.logout(r.token);
    assert.strictEqual(c.sessionUser(r.token), null);
  });
  await t('db.json tersimpan, tanpa password polos atau token polos', async () => {
    await new Promise(r => setTimeout(r, 200));
    const raw = fs.readFileSync(path.join(process.env.DATA_DIR, 'db.json'), 'utf8');
    assert.ok(raw.includes('wanzzz'));
    assert.ok(!raw.includes('passwordBaru1') && !raw.includes('budi12345') && !raw.includes('rahasia123'));
  });
  await t('teks email sesuai tujuan', async () => {
    delete require.cache[require.resolve('./mailer')];
    const real = require('./mailer');
    assert.match(real.buildOtpEmail('x', '123456', 10, 'reset').html, /mengatur ulang password/);
    assert.match(real.buildOtpEmail('x', '123456', 10).html, /menyelesaikan pendaftaranmu/);
  });
  console.log('\nSemua', n, 'uji lulus');
  process.exit(0);
})().catch(e => { console.error('GAGAL:', e); process.exit(1); });
