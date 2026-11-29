import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

// ============================================================
// SETELAN APK PRIVAT — isi sekali sebelum build, lalu tidak ada
// layar login password lagi. Kalau dikosongkan, app akan minta
// alamat server + password admin SEKALI di layar awal.
// ============================================================
const String kServer = ''; // contoh: 'namaproject.vercel.app'
const String kAdminPassword = ''; // ADMIN_PASSWORD di .env website
// Server akun (folder auth-server): daftar/masuk + OTP Gmail. Contoh: 'https://auth.domainkamu.com' atau 'http://IP:PORT'
const String kAuthServer = '';

String fixServer(String s) {
  s = s.trim();
  if (s.isEmpty) return '';
  return s.startsWith('http') ? s : 'https://$s';
}

class ApiResult {
  final int status;
  final Map<String, dynamic> data;
  ApiResult(this.status, this.data);
  bool get ok => status >= 200 && status < 300;
  String get error => (data['error'] ?? 'Error $status').toString();
}

/// Klien untuk backend Vercel (/api/*). Auth: header Authorization: Bearer <session>.
/// Sesi dibuat otomatis di belakang layar (user tidak perlu login manual).
class Api {
  String baseUrl = '';
  String session = '';
  String username = '';
  String password = '';
  String loginError = '';
  void Function()? onUnauthorized;
  void Function(String session)? onSession;
  Future<bool>? _relogin;

  Uri _u(String p) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/api/$p');

  Future<ApiResult> _send(String path, Map<String, dynamic> body, int timeoutSec) async {
    try {
      final r = await http
          .post(
            _u(path),
            headers: {
              'content-type': 'application/json',
              if (session.isNotEmpty) 'authorization': 'Bearer $session',
            },
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: timeoutSec));
      Map<String, dynamic> j = {};
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map<String, dynamic>) j = d;
      } catch (_) {}
      return ApiResult(r.statusCode, j);
    } on TimeoutException {
      return ApiResult(0, {'error': 'Timeout: server tidak merespons'});
    } catch (e) {
      return ApiResult(0, {'error': 'Tidak bisa terhubung ke server: $e'});
    }
  }

  /// Buat sesi baru ke server memakai kredensial bawaan APK.
  Future<bool> login() async {
    loginError = '';
    if (baseUrl.isEmpty) {
      loginError = 'Alamat server belum diisi';
      return false;
    }
    if (password.isEmpty) {
      loginError = 'Password admin belum diisi';
      return false;
    }
    final saved = session;
    session = '';
    final r = await _send('login', {'username': username, 'password': password, 'remember': true}, 30);
    final s = (r.data['session'] ?? '').toString();
    if (!r.ok || s.isEmpty) {
      session = saved;
      loginError = r.ok ? 'Server tidak mengirim sesi' : r.error;
      return false;
    }
    session = s;
    onSession?.call(s);
    return true;
  }

  Future<bool> ensureSession() async => session.isNotEmpty ? true : _loginOnce();

  Future<bool> _loginOnce() => _relogin ??= login().whenComplete(() => _relogin = null);

  Future<ApiResult> post(String path, Map<String, dynamic> body, {int timeoutSec = 90}) async {
    if (baseUrl.isEmpty) {
      return ApiResult(0, {'error': 'Alamat server installer belum diisi. Buka profil lalu pilih Server.'});
    }
    if (path != 'login' && session.isEmpty) await _loginOnce();
    var r = await _send(path, body, timeoutSec);
    if (r.status == 401 && path != 'login') {
      session = '';
      if (await _loginOnce()) {
        r = await _send(path, body, timeoutSec);
      } else {
        onUnauthorized?.call();
        return ApiResult(401, {'error': 'Server menolak akses. Periksa password admin / alamat server.'});
      }
    }
    return r;
  }
}

final Api api = Api();

/// Klien server akun (auth-server): /auth/*. Auth: Authorization: Bearer <token akun>.
class AuthApi {
  String baseUrl = '';
  String token = '';
  void Function()? onUnauthorized;

  Uri _u(String p) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/auth/$p');

  Future<ApiResult> post(String path, Map<String, dynamic> body, {int timeoutSec = 30}) async {
    if (baseUrl.isEmpty) {
      return ApiResult(0, {'error': 'Alamat server akun belum diisi. Ketuk ikon pengaturan di pojok layar masuk.'});
    }
    try {
      final r = await http
          .post(
            _u(path),
            headers: {
              'content-type': 'application/json',
              if (token.isNotEmpty) 'authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: timeoutSec));
      Map<String, dynamic> j = {};
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map<String, dynamic>) j = d;
      } catch (_) {}
      if (r.statusCode == 401 && path == 'me') onUnauthorized?.call(); // sesi akun dicabut / kedaluwarsa
      return ApiResult(r.statusCode, j);
    } on TimeoutException {
      return ApiResult(0, {'error': 'Timeout: server akun tidak merespons'});
    } catch (_) {
      return ApiResult(0, {'error': 'Tidak bisa terhubung ke server akun. Periksa alamat server dan koneksi internet.'});
    }
  }
}

final AuthApi auth = AuthApi();
