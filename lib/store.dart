import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

List<Map<String, String>> lm(dynamic v) => (v is List ? v : <dynamic>[])
    .whereType<Map>()
    .map((e) => e.map((k, val) => MapEntry(k.toString(), val.toString())))
    .toList();

List<String> ls(dynamic v) => (v is List ? v : <dynamic>[]).map((e) => e.toString()).toList();

/// Satu riwayat install (tersimpan permanen di HP, termasuk data login panel).
class HistoryEntry {
  String id, kind, title, status, ip;
  int startedAt;
  int? finishedAt;
  String? token, failure;
  String logTail;
  List<Map<String, String>> rows, steps;
  List<String> notes, warns;

  HistoryEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.ip,
    required this.startedAt,
    this.status = 'running',
    this.finishedAt,
    this.token,
    this.failure,
    this.logTail = '',
    List<Map<String, String>>? rows,
    List<Map<String, String>>? steps,
    List<String>? notes,
    List<String>? warns,
  })  : rows = rows ?? [],
        steps = steps ?? [],
        notes = notes ?? [],
        warns = warns ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'status': status,
        'ip': ip,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
        'token': token,
        'failure': failure,
        'logTail': logTail,
        'rows': rows,
        'steps': steps,
        'notes': notes,
        'warns': warns,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'].toString(),
        kind: j['kind'].toString(),
        title: j['title'].toString(),
        ip: (j['ip'] ?? '').toString(),
        startedAt: (j['startedAt'] as num).toInt(),
        status: (j['status'] ?? 'running').toString(),
        finishedAt: (j['finishedAt'] as num?)?.toInt(),
        token: j['token']?.toString(),
        failure: j['failure']?.toString(),
        logTail: (j['logTail'] ?? '').toString(),
        rows: lm(j['rows']),
        steps: lm(j['steps']),
        notes: ls(j['notes']),
        warns: ls(j['warns']),
      );

  /// Terapkan respons /api/status ke riwayat ini.
  void applyStatus(Map<String, dynamic> s) {
    final st = s['steps'];
    if (st is List && st.isNotEmpty) steps = lm(st);
    final sum = s['summary'];
    if (sum is Map) {
      final r = lm(sum['rows']);
      if (r.isNotEmpty) rows = r;
      notes = ls(sum['notes']);
      warns = ls(sum['warns']);
    }
    final f = s['failure'];
    if (f is Map) {
      failure = '${f['label']}: ${f['text']}';
      final lg = (f['log'] ?? '').toString();
      if (lg.isNotEmpty) logTail = lg;
    }
  }

  bool get running => status == 'running' && token != null;
}

class Store {
  static late SharedPreferences _p;
  static List<HistoryEntry> _cache = [];
  static String _acct = ''; // akun yang sedang masuk; riwayat & isian form dipisah per akun

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    _acct = _p.getString('auth_user') ?? '';
    _cache = _acct.isEmpty ? [] : _load();
  }

  // ---- akun
  static String get authToken => _p.getString('auth_token') ?? '';
  static String get accountName => _p.getString('auth_user') ?? '';
  static String get accountEmail => _p.getString('auth_email') ?? '';
  static String get username => accountName;
  static String get lastId => _p.getString('last_id') ?? '';
  static Future<void> setLastId(String v) => _p.setString('last_id', v);

  static Future<void> signIn(String name, String email, String token) async {
    await _p.setString('auth_token', token);
    await _p.setString('auth_user', name);
    await _p.setString('auth_email', email);
    await _p.setString('last_id', name);
    _acct = name;
    _cache = _load();
  }

  /// Keluar: token dihapus, data lokal TETAP ada (kembali saat masuk lagi), hanya tidak terlihat akun lain.
  static Future<void> signOut() async {
    await _p.remove('auth_token');
    await _p.remove('auth_user');
    await _p.remove('auth_email');
    _acct = '';
    _cache = [];
  }

  // ---- setelan server
  static String get server => _p.getString('server') ?? '';
  static String get session => _p.getString('session') ?? '';
  static String get password => _p.getString('adminpw') ?? '';
  static String get authServer => _p.getString('auth_server') ?? '';
  static Future<void> setServer(String v) => _p.setString('server', v);
  static Future<void> setSession(String v) => _p.setString('session', v);
  static Future<void> setPassword(String v) => _p.setString('adminpw', v);
  static Future<void> setAuthServer(String v) => _p.setString('auth_server', v);

  // isian form yang sering dipakai ulang (ip, domain panel, domain node), per akun
  static String field(String k) => _p.getString('f_${_acct}_$k') ?? '';
  static Future<void> setField(String k, String v) => _p.setString('f_${_acct}_$k', v);

  static String get _hk => 'history:$_acct';

  static List<HistoryEntry> _load() {
    var raw = _p.getString(_hk);
    if (raw == null && _acct.isNotEmpty) {
      // data dari versi sebelum ada akun: dipindahkan ke akun pertama yang masuk
      final old = _p.getString('history');
      if (old != null && old.isNotEmpty) {
        raw = old;
        _p.setString(_hk, old);
        _p.remove('history');
      }
    }
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      final out = list.map((e) => HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      for (final e in out) {
        if (e.status == 'running' && e.token == null) e.status = 'lost';
      }
      out.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      return out;
    } catch (_) {
      return [];
    }
  }

  /// Daftar riwayat (terbaru di atas). Objek-nya dipakai bersama oleh UI dan JobManager.
  static List<HistoryEntry> history() => List<HistoryEntry>.of(_cache);

  static Future<void> _save() async {
    if (_acct.isEmpty) return;
    await _p.setString(_hk, jsonEncode(_cache.take(100).map((e) => e.toJson()).toList()));
  }

  static HistoryEntry? find(String id) {
    for (final e in _cache) {
      if (e.id == id) return e;
    }
    return null;
  }

  static Future<void> upsert(HistoryEntry e, {bool persist = true}) async {
    final i = _cache.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      _cache[i] = e;
    } else {
      _cache.insert(0, e);
    }
    if (_cache.length > 100) _cache = _cache.sublist(0, 100);
    if (persist) await _save();
  }

  static Future<void> remove(String id) async {
    _cache.removeWhere((x) => x.id == id);
    await _save();
  }

  static Future<void> clearHistory() async {
    // job yang masih berjalan tetap dipertahankan supaya tidak hilang dari pemantauan
    _cache = _cache.where((e) => e.running).toList();
    await _save();
  }
}

/// Pemantau semua job install/uninstall. Hidup di level aplikasi (bukan di layar),
/// jadi reload / pindah halaman tidak menghentikan pemantauan.
/// - Timer polling HANYA aktif selama ada job berjalan.
/// - Layanan latar belakang Android (foreground service) HANYA menyala selama ada job
///   berjalan, dan mati otomatis begitu semua selesai (plus batas 4 jam sebagai pengaman).
class JobManager extends ChangeNotifier with WidgetsBindingObserver {
  JobManager._();
  static final JobManager i = JobManager._();

  static const MethodChannel _ch = MethodChannel('dawz/bg');
  static const int maxAgeMs = 4 * 60 * 60 * 1000;

  Timer? _timer;
  bool _observing = false;
  int _serviceCount = 0;
  final Set<String> _busy = {};
  final Map<String, int> _lastSave = {};

  /// status singkat per job (mis. "berjalan", "koneksi terganggu")
  final Map<String, String> live = {};

  /// log terbaru per job (dalam memori)
  final Map<String, String> logs = {};

  List<HistoryEntry> get running => Store.history().where((e) => e.running).toList();

  /// Panggil saat app dibuka dan setiap ada job baru.
  void start() {
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    _refresh();
    if (running.isNotEmpty) tick();
  }

  /// Dipanggil saat keluar akun: hentikan timer + layanan latar belakang. Job di VPS tidak disentuh.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _busy.clear();
    _lastSave.clear();
    live.clear();
    logs.clear();
    _setService(0);
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && running.isNotEmpty) tick();
  }

  void _refresh() {
    final n = running.length;
    if (n == 0) {
      _timer?.cancel();
      _timer = null;
      _setService(0);
      return;
    }
    _timer ??= Timer.periodic(const Duration(seconds: 3), (_) => tick());
    _setService(n);
  }

  Future<void> _setService(int n) async {
    if (n == _serviceCount) return;
    _serviceCount = n;
    try {
      if (n > 0) {
        await _ch.invokeMethod('start', {'text': '$n proses installer dipantau'});
      } else {
        await _ch.invokeMethod('stop');
      }
    } catch (_) {
      // di luar Android / channel tidak ada: abaikan, polling tetap jalan selama app hidup
    }
  }

  Future<void> tick() async {
    final list = running;
    if (list.isEmpty) {
      _refresh();
      return;
    }
    await Future.wait(list.map(_poll));
  }

  Future<void> _finish(HistoryEntry en, String status, {String? failure}) async {
    en.status = status;
    if (failure != null) en.failure ??= failure;
    en.finishedAt = DateTime.now().millisecondsSinceEpoch;
    en.token = null;
    await Store.upsert(en);
    live.remove(en.id);
    _lastSave.remove(en.id);
    notifyListeners();
    _refresh();
  }

  Future<void> _poll(HistoryEntry en) async {
    final tok = en.token;
    if (tok == null || _busy.contains(en.id)) return;

    if (DateTime.now().millisecondsSinceEpoch - en.startedAt > maxAgeMs) {
      unawaited(api.post('stop', {'token': tok, 'action': 'cleanup'}));
      await _finish(en, 'lost', failure: 'Pemantauan dihentikan karena lebih dari 4 jam. Cek VPS langsung.');
      return;
    }

    _busy.add(en.id);
    try {
      final r = await api.post('status', {'token': tok}, timeoutSec: 60);
      if (!r.ok) {
        live[en.id] = r.error;
        notifyListeners();
        return;
      }
      final s = r.data;
      final status = (s['status'] ?? '').toString();
      if (status == 'conn_error') {
        live[en.id] = 'Koneksi ke VPS terganggu, mencoba lagi...';
        notifyListeners();
        return;
      }
      en.applyStatus(s);
      final lg = (s['log'] ?? '').toString();
      if (lg.isNotEmpty) {
        logs[en.id] = lg.length > 12000 ? lg.substring(lg.length - 12000) : lg;
        en.logTail = lg.length > 6000 ? lg.substring(lg.length - 6000) : lg;
      }
      final terminal = ['done', 'failed', 'lost', 'cancelled', 'missing'].contains(status);
      if (terminal) {
        unawaited(api.post('stop', {'token': tok, 'action': 'cleanup'}));
        await _finish(
          en,
          status == 'missing' ? 'lost' : status,
          failure: status == 'missing' ? (s['error'] ?? 'Data job di VPS sudah tidak ada').toString() : null,
        );
        return;
      }
      live[en.id] = {'starting': 'menyiapkan runner di VPS...', 'running': 'berjalan'}[status] ?? status;
      final now = DateTime.now().millisecondsSinceEpoch;
      final persist = now - (_lastSave[en.id] ?? 0) > 15000;
      if (persist) _lastSave[en.id] = now;
      await Store.upsert(en, persist: persist);
      notifyListeners();
    } finally {
      _busy.remove(en.id);
    }
  }

  Future<String?> cancel(HistoryEntry en) async {
    final tok = en.token;
    if (tok == null) return 'Job sudah selesai';
    final r = await api.post('stop', {'token': tok, 'action': 'cancel'});
    if (r.ok) unawaited(tick());
    return r.ok ? null : r.error;
  }
}
