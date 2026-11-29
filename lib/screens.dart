import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'actions.dart';
import 'api.dart';
import 'store.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

// ---------------------------------------------------------------- tema
// Palet diambil dari ilustrasi ikon: merah bunga, cokelat rambut, mata amber, rumbai ungu.
class C {
  static const bg = Color(0xFF120A0C);
  static const surface = Color(0xFF1C1114);
  static const surfaceHi = Color(0xFF281A1E);
  static const line = Color(0x26FFE3D6);
  static const crimson = Color(0xFFD62E4B);
  static const crimsonDeep = Color(0xFF7E1629);
  static const amber = Color(0xFFFFB347);
  static const violet = Color(0xFF9C8CFF);
  static const rose = Color(0xFFFF9EB1);
  static const cream = Color(0xFFFFF1E8);
  static const dim = Color(0xFFBFA9A0);
  static const mute = Color(0xFF8A7772);
  static const ok = Color(0xFF63D79A);
  static const bad = Color(0xFFFF6B81);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: C.crimson, brightness: Brightness.dark).copyWith(
    primary: C.crimson,
    onPrimary: Colors.white,
    secondary: C.amber,
    surface: C.surface,
    onSurface: C.cream,
    error: C.bad,
  );
  OutlineInputBorder ob(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: C.cream,
      titleTextStyle: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w700, color: C.cream),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface,
      border: ob(C.line),
      enabledBorder: ob(C.line),
      focusedBorder: ob(C.crimson, 1.6),
      labelStyle: const TextStyle(color: C.dim),
      hintStyle: const TextStyle(color: C.mute),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.crimson,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.cream,
        side: const BorderSide(color: C.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.rose)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF170D10),
      indicatorColor: C.crimson.withAlpha(70),
      height: 66,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.surfaceHi,
      contentTextStyle: const TextStyle(color: C.cream),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerColor: C.line,
  );
}

// ---------------------------------------------------------------- helpers
String fmtTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String t(int n) => n.toString().padLeft(2, '0');
  return '${t(d.day)}/${t(d.month)} ${t(d.hour)}:${t(d.minute)}';
}

String fmtDur(int ms) {
  if (ms < 0) ms = 0;
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  if (h > 0) return '${h}j ${m}m';
  if (m > 0) return '${m}m ${sec.toString().padLeft(2, '0')}d';
  return '${sec}d';
}

int elapsed(HistoryEntry e) => (e.finishedAt ?? DateTime.now().millisecondsSinceEpoch) - e.startedAt;

Future<bool> confirmDialog(BuildContext context, String msg) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: C.surfaceHi,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Text(msg, style: const TextStyle(height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lanjut')),
      ],
    ),
  );
  return r == true;
}

void toast(BuildContext context, String m) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
}

Color statusColor(String s) {
  switch (s) {
    case 'done':
      return C.ok;
    case 'failed':
      return C.bad;
    case 'lost':
    case 'cancelled':
      return C.violet;
    default:
      return C.amber;
  }
}

String statusLabel(String s) =>
    {'running': 'berjalan', 'done': 'selesai', 'failed': 'gagal', 'lost': 'terhenti', 'cancelled': 'dibatalkan'}[s] ?? s;

const TextStyle mono = TextStyle(fontFamily: 'monospace', fontSize: 12.5);

final RegExp _ansi = RegExp(r'\x1B\[[0-9;?]*[A-Za-z]');
String cleanLog(String s) => s.replaceAll(_ansi, '').replaceAll('\r', '');

String lastLines(String s, int n) {
  final l = cleanLog(s).split('\n');
  return (l.length > n ? l.sublist(l.length - n) : l).join('\n').trim();
}

const Map<String, IconData> actionIcons = {
  'install_all': Icons.rocket_launch_rounded,
  'install_panel': Icons.dashboard_customize_rounded,
  'install_wings': Icons.cloud_sync_rounded,
  'uninstall_all': Icons.delete_sweep_rounded,
  'uninstall_panel': Icons.layers_clear_rounded,
  'uninstall_wings': Icons.cloud_off_rounded,
  'protect_install': Icons.shield_rounded,
  'protect_uninstall': Icons.remove_moderator_rounded,
  'createnode': Icons.hub_rounded,
  'swings': Icons.play_circle_rounded,
  'cwings': Icons.monitor_heart_rounded,
  'tema_depend': Icons.extension_rounded,
  'tema_nebula': Icons.auto_awesome_rounded,
  'tema_bg': Icons.wallpaper_rounded,
  'tema_bg_off': Icons.hide_image_rounded,
  'tema_off': Icons.format_color_reset_rounded,
};

const Map<String, Color> groupTint = {
  'Install': C.crimson,
  'Uninstall': C.amber,
  'Protect': C.violet,
  'Tools': C.ok,
  'Tema': C.rose,
};

/// Buka form aksi. Kalau job dimulai, form menutup dengan hasil true -> pindah ke tab Proses.
Future<void> openAction(BuildContext context, ActionDef a, VoidCallback onProcess, {Map<String, String> initial = const {}}) async {
  final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => FormScreen(action: a, initial: initial)));
  if (r == true && context.mounted) {
    toast(context, '${a.title} dimulai — pantau di tab Proses');
    onProcess();
  }
}

// ---------------------------------------------------------------- widget bersama
class Avatar extends StatelessWidget {
  final double size;
  const Avatar({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [C.crimson, C.amber], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: ClipOval(child: Image.asset('assets/avatar.jpg', fit: BoxFit.cover)),
    );
  }
}

class SectionCard extends StatelessWidget {
  final Widget child;
  final Color? border;
  final EdgeInsets padding;
  const SectionCard({super.key, required this.child, this.border, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border ?? C.line),
      ),
      child: child,
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(34),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class CredCard extends StatelessWidget {
  final List<Map<String, String>> rows;
  final String title;
  final Color color;
  const CredCard({super.key, required this.rows, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    final all = rows.map((r) => '${r['k']}: ${r['v']}').join('\n');
    return SectionCard(
      border: color.withAlpha(150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.vpn_key_rounded, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(width: 104, child: Text(r['k'] ?? '', style: const TextStyle(color: C.dim, fontSize: 12.5))),
                  Expanded(child: SelectableText(r['v'] ?? '', style: mono)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_rounded, size: 18, color: C.dim),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r['v'] ?? ''));
                      toast(context, '${r['k']} disalin');
                    },
                  ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: all));
              toast(context, 'Semua data disalin');
            },
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Salin semua'),
          ),
        ],
      ),
    );
  }
}

/// Tampilan log gaya terminal; otomatis ikut ke baris terbaru kecuali pengguna sedang scroll ke atas.
class LogView extends StatefulWidget {
  final String text;
  final double height;
  const LogView({super.key, required this.text, this.height = 260});
  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  final sc = ScrollController();

  void _jump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sc.hasClients) sc.jumpTo(sc.position.maxScrollExtent);
    });
  }

  @override
  void initState() {
    super.initState();
    _jump();
  }

  @override
  void didUpdateWidget(LogView old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    final stick = !sc.hasClients || sc.position.pixels >= sc.position.maxScrollExtent - 80;
    if (stick) _jump();
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = lastLines(widget.text, 400);
    return Container(
      height: widget.height,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0507),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.line),
      ),
      child: SingleChildScrollView(
        controller: sc,
        child: SelectableText(
          t.isEmpty ? 'menunggu log dari VPS...' : t,
          style: mono.copyWith(color: t.isEmpty ? C.mute : const Color(0xFFE9D7CE), height: 1.4),
        ),
      ),
    );
  }
}

class StepRow extends StatelessWidget {
  final Map<String, String> step;
  const StepRow(this.step, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = step['status'] ?? 'pending';
    Widget icon;
    switch (st) {
      case 'ok':
        icon = const Icon(Icons.check_circle_rounded, size: 20, color: C.ok);
        break;
      case 'failed':
        icon = const Icon(Icons.error_rounded, size: 20, color: C.bad);
        break;
      case 'running':
        icon = const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: C.crimson));
        break;
      case 'waiting':
        icon = const Icon(Icons.hourglass_top_rounded, size: 20, color: C.amber);
        break;
      case 'skipped':
        icon = const Icon(Icons.skip_next_rounded, size: 20, color: C.mute);
        break;
      case 'cancelled':
        icon = const Icon(Icons.stop_circle_rounded, size: 20, color: C.violet);
        break;
      default:
        icon = const Icon(Icons.radio_button_unchecked_rounded, size: 20, color: C.mute);
    }
    final active = st == 'running';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(width: 24, child: Center(child: icon)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            step['label'] ?? '',
            style: TextStyle(
              color: active ? C.cream : (st == 'pending' || st == 'skipped' ? C.dim : C.cream),
              fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        if (st == 'waiting') const Text('jeda...', style: TextStyle(color: C.mute, fontSize: 12)),
      ]),
    );
  }
}

double progressOf(HistoryEntry e) {
  if (e.steps.isEmpty) return 0;
  final ok = e.steps.where((s) => s['status'] == 'ok' || s['status'] == 'skipped').length;
  return ok / e.steps.length;
}

String currentStep(HistoryEntry e) {
  for (final s in e.steps) {
    if (s['status'] == 'running' || s['status'] == 'waiting') return s['label'] ?? '';
  }
  for (final s in e.steps) {
    if (s['status'] == 'pending') return s['label'] ?? '';
  }
  return '';
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: C.crimson.withAlpha(30), shape: BoxShape.circle),
            child: Icon(icon, size: 34, color: C.rose),
          ),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.dim, height: 1.4)),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 18), child: action),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- akun: masuk / daftar / OTP
final RegExp _userRe = RegExp(r'^[a-z0-9_.]{3,20}$');
final RegExp _mailRe = RegExp(r'^[^\s@]{1,64}@[^\s@]+\.[^\s@]{2,}$');

/// Simpan akun + token, lanjutkan pemantauan job milik akun ini, lalu masuk ke Home (otomatis login).
Future<void> completeSignIn(BuildContext context, Map<String, dynamic> data) async {
  final token = (data['token'] ?? '').toString();
  final u = data['user'];
  if (token.isEmpty || u is! Map) {
    toast(context, 'Respons server tidak lengkap');
    return;
  }
  final name = (u['username'] ?? '').toString();
  await Store.signIn(name, (u['email'] ?? '').toString(), token);
  auth.token = token;
  api.username = name;
  JobManager.i.start();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (r) => false);
}

Future<void> showServerSettings(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.surfaceHi,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _ServerSheet(),
    );

class _ServerSheet extends StatefulWidget {
  const _ServerSheet();
  @override
  State<_ServerSheet> createState() => _ServerSheetState();
}

class _ServerSheetState extends State<_ServerSheet> {
  final authC = TextEditingController(text: kAuthServer.isNotEmpty ? kAuthServer : Store.authServer);
  final instC = TextEditingController(text: kServer.isNotEmpty ? kServer : Store.server);
  final pwC = TextEditingController();

  @override
  void dispose() {
    authC.dispose();
    instC.dispose();
    pwC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (kAuthServer.isEmpty) {
      final s = fixServer(authC.text);
      await Store.setAuthServer(s);
      auth.baseUrl = s;
    }
    if (kServer.isEmpty) {
      final s = fixServer(instC.text);
      await Store.setServer(s);
      if (s != api.baseUrl) api.session = '';
      api.baseUrl = s;
    }
    if (kAdminPassword.isEmpty && pwC.text.isNotEmpty) {
      await Store.setPassword(pwC.text);
      api.password = pwC.text;
      api.session = '';
    }
    if (mounted) {
      toast(context, 'Pengaturan server disimpan');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Pengaturan server', style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Kolom yang sudah diisi permanen di api.dart tidak bisa diubah di sini.', style: TextStyle(color: C.dim, fontSize: 12.5)),
          const SizedBox(height: 16),
          TextField(
            controller: authC,
            enabled: kAuthServer.isEmpty,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Server akun (OTP)', hintText: 'https://auth.domainkamu.com'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: instC,
            enabled: kServer.isEmpty,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Server installer', hintText: 'namaproject.vercel.app'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pwC,
            enabled: kAdminPassword.isEmpty,
            obscureText: true,
            decoration: InputDecoration(labelText: 'Password admin installer', hintText: Store.password.isEmpty ? '' : 'kosongkan jika tidak diubah'),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: _save, child: const Text('Simpan')),
        ]),
      ),
    );
  }
}

class _PwField extends StatefulWidget {
  final TextEditingController c;
  final String label;
  final TextInputAction action;
  final ValueChanged<String>? onSubmit;
  const _PwField({required this.c, required this.label, this.action = TextInputAction.next, this.onSubmit});
  @override
  State<_PwField> createState() => _PwFieldState();
}

class _PwFieldState extends State<_PwField> {
  bool hide = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.c,
      obscureText: hide,
      textInputAction: widget.action,
      onSubmitted: widget.onSubmit,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_rounded),
        suffixIcon: IconButton(
          icon: Icon(hide ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
          onPressed: () => setState(() => hide = !hide),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final String notice;
  const LoginScreen({super.key, this.notice = ''});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool register = false;
  bool busy = false;
  String err = '';
  final idC = TextEditingController(text: Store.lastId);
  final pwC = TextEditingController();
  final userC = TextEditingController();
  final mailC = TextEditingController();
  final pw1C = TextEditingController();
  final pw2C = TextEditingController();

  @override
  void dispose() {
    for (final c in [idC, pwC, userC, mailC, pw1C, pw2C]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fail(String m) => setState(() {
        busy = false;
        err = m;
      });

  Future<void> _login() async {
    final id = idC.text.trim();
    if (id.isEmpty || pwC.text.isEmpty) return _fail('Isi username/Gmail dan password');
    setState(() {
      busy = true;
      err = '';
    });
    final r = await auth.post('login', {'id': id, 'password': pwC.text});
    if (!mounted) return;
    if (!r.ok) return _fail(r.error);
    await completeSignIn(context, r.data);
  }

  Future<void> _register() async {
    final u = userC.text.trim().toLowerCase();
    final m = mailC.text.trim().toLowerCase();
    if (!_userRe.hasMatch(u)) return _fail('Username 3-20 karakter: huruf kecil, angka, titik, atau garis bawah');
    if (!_mailRe.hasMatch(m)) return _fail('Format Gmail tidak valid');
    if (pw1C.text.length < 8) return _fail('Password minimal 8 karakter');
    if (pw1C.text != pw2C.text) return _fail('Konfirmasi password tidak sama');
    setState(() {
      busy = true;
      err = '';
    });
    final r = await auth.post('register', {'username': u, 'email': m, 'password': pw1C.text});
    if (!mounted) return;
    if (!r.ok) {
      if (r.data['resendIn'] != null) {
        // kode untuk email ini baru saja dikirim: lanjut ke layar kode saja
        setState(() => busy = false);
        return _openOtp(m, false, (r.data['resendIn'] as num).toInt());
      }
      return _fail(r.error);
    }
    setState(() => busy = false);
    _openOtp(m, false, (r.data['resendIn'] as num?)?.toInt() ?? 60);
  }

  void _openOtp(String mail, bool reset, int wait) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => OtpScreen(email: mail, reset: reset, resendIn: wait)));
  }

  Future<void> _forgot() async {
    final c = TextEditingController(text: idC.text.contains('@') ? idC.text.trim() : '');
    final mail = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.surfaceHi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Lupa password', style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Kode OTP untuk atur ulang password akan dikirim ke Gmail akunmu.', style: TextStyle(color: C.dim, height: 1.4)),
          const SizedBox(height: 14),
          TextField(controller: c, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Gmail')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim().toLowerCase()), child: const Text('Kirim kode')),
        ],
      ),
    );
    if (mail == null || !mounted) return;
    if (!_mailRe.hasMatch(mail)) return _fail('Format Gmail tidak valid');
    setState(() {
      busy = true;
      err = '';
    });
    final r = await auth.post('forgot', {'email': mail});
    if (!mounted) return;
    if (!r.ok) return _fail(r.error);
    setState(() => busy = false);
    _openOtp(mail, true, (r.data['resendIn'] as num?)?.toInt() ?? 60);
  }

  Widget _tab(String t, bool active, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: busy ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: active ? C.crimson : Colors.transparent, borderRadius: BorderRadius.circular(12)),
            child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: active ? Colors.white : C.dim)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        const _Backdrop(),
        SafeArea(
          child: Stack(children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: ClipRRect(borderRadius: BorderRadius.circular(30), child: Image.asset('assets/avatar.jpg', width: 112, height: 112, fit: BoxFit.cover))),
                    const SizedBox(height: 16),
                    const Text('DAWZ Installer', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'serif', fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(register ? 'Buat akun baru, kode OTP dikirim ke Gmail-mu.' : 'Masuk dengan username atau Gmail.', textAlign: TextAlign.center, style: const TextStyle(color: C.dim)),
                    if (widget.notice.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 10), child: Text(widget.notice, textAlign: TextAlign.center, style: const TextStyle(color: C.amber, fontSize: 13))),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(15), border: Border.all(color: C.line)),
                      child: Row(children: [
                        _tab('Masuk', !register, () => setState(() {
                              register = false;
                              err = '';
                            })),
                        _tab('Daftar', register, () => setState(() {
                              register = true;
                              err = '';
                            })),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    if (!register) ...[
                      TextField(
                        controller: idC,
                        autocorrect: false,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Username atau Gmail', prefixIcon: Icon(Icons.person_rounded)),
                      ),
                      const SizedBox(height: 12),
                      _PwField(c: pwC, label: 'Password', action: TextInputAction.done, onSubmit: (_) => busy ? null : _login()),
                      const SizedBox(height: 18),
                      FilledButton(onPressed: busy ? null : _login, child: Text(busy ? 'Memproses...' : 'Masuk')),
                      Align(alignment: Alignment.center, child: TextButton(onPressed: busy ? null : _forgot, child: const Text('Lupa password?'))),
                    ] else ...[
                      TextField(
                        controller: userC,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Username', hintText: 'huruf kecil, angka, . _', prefixIcon: Icon(Icons.person_rounded)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: mailC,
                        autocorrect: false,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Gmail', prefixIcon: Icon(Icons.mail_rounded)),
                      ),
                      const SizedBox(height: 12),
                      _PwField(c: pw1C, label: 'Password (min. 8 karakter)'),
                      const SizedBox(height: 12),
                      _PwField(c: pw2C, label: 'Ulangi password', action: TextInputAction.done, onSubmit: (_) => busy ? null : _register()),
                      const SizedBox(height: 18),
                      FilledButton(onPressed: busy ? null : _register, child: Text(busy ? 'Mengirim kode...' : 'Kirim kode OTP')),
                    ],
                    if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(err, textAlign: TextAlign.center, style: const TextStyle(color: C.bad, height: 1.35))),
                  ]),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 8,
              child: IconButton(tooltip: 'Pengaturan server', onPressed: () => showServerSettings(context), icon: const Icon(Icons.settings_rounded, color: C.dim)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Layar kode OTP dari Gmail. reset=false: verifikasi pendaftaran (langsung masuk). reset=true: atur ulang password.
class OtpScreen extends StatefulWidget {
  final String email;
  final bool reset;
  final int resendIn;
  const OtpScreen({super.key, required this.email, required this.reset, required this.resendIn});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final codeC = TextEditingController();
  final pw1C = TextEditingController();
  final pw2C = TextEditingController();
  Timer? timer;
  int left = 0;
  bool busy = false;
  String err = '', info = '';

  @override
  void initState() {
    super.initState();
    left = widget.resendIn;
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left > 0 && mounted) setState(() => left--);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    codeC.dispose();
    pw1C.dispose();
    pw2C.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = codeC.text.trim();
    if (code.length != 6) return setState(() => err = 'Masukkan 6 digit kode');
    if (widget.reset) {
      if (pw1C.text.length < 8) return setState(() => err = 'Password baru minimal 8 karakter');
      if (pw1C.text != pw2C.text) return setState(() => err = 'Konfirmasi password tidak sama');
    }
    setState(() {
      busy = true;
      err = '';
      info = '';
    });
    final r = await auth.post(widget.reset ? 'reset' : 'verify', {
      'email': widget.email,
      'code': code,
      if (widget.reset) 'password': pw1C.text,
    });
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        busy = false;
        err = r.error;
      });
      return;
    }
    await completeSignIn(context, r.data);
  }

  Future<void> _resend() async {
    setState(() {
      err = '';
      info = '';
    });
    final r = await auth.post('resend', {'email': widget.email});
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        left = (r.data['resendIn'] as num?)?.toInt() ?? 60;
        info = 'Kode baru dikirim. Cek Kotak Masuk atau folder Spam.';
      } else {
        if (r.data['resendIn'] != null) left = (r.data['resendIn'] as num).toInt();
        err = r.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.reset ? 'Atur ulang password' : 'Verifikasi Gmail')),
      body: Stack(children: [
        const _Backdrop(),
        SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: C.crimson.withAlpha(34), shape: BoxShape.circle),
              child: const Icon(Icons.mark_email_read_rounded, size: 30, color: C.rose),
            ),
            const SizedBox(height: 16),
            Text('Kode dikirim ke', style: const TextStyle(color: C.dim)),
            Text(widget.email, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            const Text('Berlaku 10 menit. Kalau belum masuk, cek folder Spam.', style: TextStyle(color: C.mute, fontSize: 12.5)),
            const SizedBox(height: 22),
            TextField(
              controller: codeC,
              autofocus: true,
              maxLength: 6,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontFamily: 'monospace', fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 12),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
              onChanged: (v) {
                if (!widget.reset && v.length == 6 && !busy) _verify();
              },
            ),
            if (widget.reset) ...[
              const SizedBox(height: 12),
              _PwField(c: pw1C, label: 'Password baru (min. 8 karakter)'),
              const SizedBox(height: 12),
              _PwField(c: pw2C, label: 'Ulangi password baru', action: TextInputAction.done, onSubmit: (_) => busy ? null : _verify()),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: busy ? null : _verify, child: Text(busy ? 'Memeriksa...' : (widget.reset ? 'Simpan password & masuk' : 'Verifikasi & masuk'))),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: left > 0 || busy ? null : _resend,
                child: Text(left > 0 ? 'Kirim ulang kode (${left}d)' : 'Kirim ulang kode'),
              ),
            ),
            if (info.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(info, textAlign: TextAlign.center, style: const TextStyle(color: C.ok))),
            if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, textAlign: TextAlign.center, style: const TextStyle(color: C.bad, height: 1.35))),
          ]),
        ),
      ]),
    );
  }
}

/// Latar: lingkaran merah besar di pojok kanan atas, gema dari ilustrasi ikon.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(children: [
          Positioned(
            top: -150,
            right: -130,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [C.crimson.withAlpha(120), C.crimson.withAlpha(0)]),
              ),
            ),
          ),
          Positioned(
            bottom: -170,
            left: -150,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [C.violet.withAlpha(36), C.violet.withAlpha(0)]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- home
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    api.ensureSession(); // sesi installer dibuat diam-diam
    auth.post('me', {}); // pastikan akun masih valid (kalau dicabut server -> kembali ke layar masuk)
  }

  Future<void> _logout() async {
    final n = JobManager.i.running.length;
    final msg = n > 0
        ? 'Keluar dari akun? $n proses masih berjalan di VPS; pemantauan berhenti sampai kamu masuk lagi.'
        : 'Keluar dari akun? Riwayat tetap tersimpan di HP dan kembali saat kamu masuk lagi.';
    if (!await confirmDialog(context, msg)) return;
    unawaited(auth.post('logout', {}, timeoutSec: 8));
    JobManager.i.stop();
    await Store.signOut();
    auth.token = '';
    api.username = '';
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  void _goProcess() => setState(() => tab = 1);

  Future<void> _profile() async {
    final act = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.surfaceHi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Avatar(size: 72),
          const SizedBox(height: 12),
          Text(Store.username, style: const TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(Store.accountEmail, style: const TextStyle(color: C.dim, fontSize: 12.5)),
          const SizedBox(height: 14),
          const Text(
            'Latar belakang aktif hanya saat ada install/uninstall berjalan, lalu mati sendiri.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.mute, fontSize: 12, height: 1.4),
          ),
        ]),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'server'), child: const Text('Server')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'logout'), child: const Text('Keluar', style: TextStyle(color: C.bad))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    );
    if (!mounted) return;
    if (act == 'logout') await _logout();
    if (act == 'server') await showServerSettings(context);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      MenuPage(onProcess: _goProcess),
      ProcessPage(onMenu: () => setState(() => tab = 0)),
      PanelPage(onProcess: _goProcess),
      const HistoryPage(),
      const SubdomainPage(),
    ];
    return Scaffold(
      body: Stack(children: [
        const _Backdrop(),
        SafeArea(
          bottom: false,
          child: Column(children: [
            ListenableBuilder(
              listenable: JobManager.i,
              builder: (context, _) {
                final n = JobManager.i.running.length;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                  child: Row(children: [
                    GestureDetector(onTap: _profile, child: const Avatar(size: 46)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Halo, ${Store.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w800)),
                        Text(n > 0 ? '$n proses berjalan di VPS' : 'Semua tenang, siap memasang', style: TextStyle(color: n > 0 ? C.amber : C.dim, fontSize: 12.5)),
                      ]),
                    ),
                  ]),
                );
              },
            ),
            Expanded(child: pages[tab]),
          ]),
        ),
      ]),
      bottomNavigationBar: ListenableBuilder(
        listenable: JobManager.i,
        builder: (context, _) {
          final n = JobManager.i.running.length;
          return NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Menu'),
              NavigationDestination(
                icon: Badge(label: Text('$n'), isLabelVisible: n > 0, child: const Icon(Icons.terminal_outlined)),
                selectedIcon: Badge(label: Text('$n'), isLabelVisible: n > 0, child: const Icon(Icons.terminal_rounded)),
                label: 'Proses',
              ),
              const NavigationDestination(icon: Icon(Icons.dns_outlined), selectedIcon: Icon(Icons.dns_rounded), label: 'Panel'),
              const NavigationDestination(icon: Icon(Icons.history_rounded), selectedIcon: Icon(Icons.history_rounded), label: 'Riwayat'),
              const NavigationDestination(icon: Icon(Icons.language_outlined), selectedIcon: Icon(Icons.language_rounded), label: 'Subdomain'),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- menu
class MenuPage extends StatelessWidget {
  final VoidCallback onProcess;
  const MenuPage({super.key, required this.onProcess});

  Widget _hero(BuildContext context, ActionDef a) {
    return GestureDetector(
      onTap: () => openAction(context, a, onProcess),
      child: Container(
        height: 176,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(colors: [C.crimsonDeep, C.crimson], begin: Alignment.bottomLeft, end: Alignment.topRight),
        ),
        child: Stack(children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 190,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black], stops: [0.0, 0.55]).createShader(r),
              child: Image.asset('assets/avatar.jpg', fit: BoxFit.cover, alignment: const Alignment(0.2, -0.3)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
              const Text('Install ALL', style: TextStyle(fontFamily: 'serif', fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 4),
              const SizedBox(
                width: 190,
                child: Text('Panel, Wings, Node, dan setup otomatis dalam sekali jalan', style: TextStyle(color: Color(0xFFFFE3E8), fontSize: 12.5, height: 1.35)),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('Mulai', style: TextStyle(color: C.crimsonDeep, fontWeight: FontWeight.w800)),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: C.crimsonDeep),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _tile(BuildContext context, ActionDef a) {
    final tint = groupTint[a.group] ?? C.crimson;
    return Material(
      color: C.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openAction(context, a, onProcess),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: tint.withAlpha(36), borderRadius: BorderRadius.circular(11)),
              child: Icon(actionIcons[a.id] ?? Icons.bolt_rounded, size: 19, color: tint),
            ),
            const SizedBox(height: 8),
            Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            const SizedBox(height: 2),
            Expanded(child: Text(a.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.dim, fontSize: 11.5, height: 1.3))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String>[];
    for (final a in actions) {
      if (!groups.contains(a.group)) groups.add(a.group);
    }
    final children = <Widget>[_hero(context, actions.firstWhere((a) => a.id == 'install_all'))];
    for (final g in groups) {
      final items = actions.where((a) => a.group == g && a.id != 'install_all').toList();
      if (items.isEmpty) continue;
      children.add(Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10, left: 2),
        child: Row(children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: groupTint[g] ?? C.crimson, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(g, style: const TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      ));
      children.add(GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 132,
        ),
        children: [for (final a in items) _tile(context, a)],
      ));
    }
    children.add(const Padding(
      padding: EdgeInsets.only(top: 22, bottom: 28),
      child: Text(
        'Setiap proses berjalan di VPS, jadi aman kalau app ditutup. Beberapa installer bisa jalan bersamaan; pantau semuanya di tab Proses.',
        style: TextStyle(color: C.mute, fontSize: 12, height: 1.45),
      ),
    ));
    return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 8), children: children);
  }
}

// ---------------------------------------------------------------- form
class FormScreen extends StatefulWidget {
  final ActionDef action;
  final Map<String, String> initial;
  const FormScreen({super.key, required this.action, this.initial = const {}});
  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  final Map<String, TextEditingController> c = {};
  bool busy = false;
  String err = '';
  String out = '';

  static const remembered = ['ip', 'domainpanel', 'domainnode'];

  @override
  void initState() {
    super.initState();
    for (final f in widget.action.fields) {
      final saved = remembered.contains(f.key) ? Store.field(f.key) : '';
      final init = widget.initial[f.key];
      c[f.key] = TextEditingController(text: init ?? (f.def.isNotEmpty ? f.def : saved));
    }
  }

  @override
  void dispose() {
    for (final t in c.values) {
      t.dispose();
    }
    super.dispose();
  }

  Map<String, String> _params() {
    final p = <String, String>{};
    for (final f in widget.action.fields) {
      final v = c[f.key]!.text.trim();
      p[f.key] = v;
      if (remembered.contains(f.key)) Store.setField(f.key, v);
    }
    return p;
  }

  Future<void> _quick(String kind) async {
    setState(() {
      busy = true;
      err = '';
      out = '';
    });
    final r = await api.post('quick', {'kind': kind, 'params': _params()});
    if (!mounted) return;
    setState(() {
      busy = false;
      if (r.ok) {
        out = '${r.data['title']}\n${r.data['text']}';
      } else {
        err = r.error;
      }
    });
  }

  Future<void> _run() async {
    final a = widget.action;
    if (a.quick) return _quick('cwings');
    final p = _params();
    final ip = p['ip'] ?? '';
    final warn = a.group == 'Uninstall' ? '\n\nPERINGATAN: data akan terhapus.' : '';
    final dup = ip.isNotEmpty && Store.history().any((e) => e.running && e.ip == ip);
    final dupMsg = dup ? '\n\nVPS $ip masih punya proses yang berjalan. Dua proses di VPS yang sama bisa saling bentrok.' : '';
    if (!await confirmDialog(context, 'Jalankan: ${a.title}?$warn$dupMsg')) return;
    setState(() {
      busy = true;
      err = '';
      out = '';
    });
    final r = await api.post('start', {'kind': a.id, 'params': p});
    if (!mounted) return;
    setState(() => busy = false);
    if (!r.ok) {
      setState(() => err = r.error);
      return;
    }
    if (r.data['noop'] == true) {
      setState(() => err = '${r.data['message']}');
      return;
    }
    final e = HistoryEntry(
      id: r.data['id'].toString(),
      kind: a.id,
      title: r.data['title'].toString(),
      ip: ip,
      startedAt: DateTime.now().millisecondsSinceEpoch,
      token: r.data['token'].toString(),
      rows: lm(r.data['rows']),
      steps: lm(r.data['steps']).map((m) => {...m, 'status': 'pending'}).toList(),
    );
    await Store.upsert(e); // data login langsung tersimpan di riwayat, walau nanti ada langkah yang gagal
    JobManager.i.start(); // mulai pemantauan (+ layanan latar belakang selama job berjalan)
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    final tint = groupTint[a.group] ?? C.crimson;
    return Scaffold(
      appBar: AppBar(title: Text(a.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: tint.withAlpha(36), borderRadius: BorderRadius.circular(14)),
              child: Icon(actionIcons[a.id] ?? Icons.bolt_rounded, color: tint),
            ),
            const SizedBox(width: 12),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: Text(a.desc, style: const TextStyle(color: C.dim, height: 1.4)))),
          ]),
          if (a.note.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.amber.withAlpha(24), borderRadius: BorderRadius.circular(14), border: Border.all(color: C.amber.withAlpha(90))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline_rounded, size: 18, color: C.amber),
                const SizedBox(width: 8),
                Expanded(child: Text(a.note, style: const TextStyle(color: C.amber, fontSize: 12.5, height: 1.4))),
              ]),
            ),
          const SizedBox(height: 6),
          for (final f in a.fields)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                controller: c[f.key],
                obscureText: f.secret,
                minLines: f.multiline ? 3 : 1,
                maxLines: f.multiline ? 5 : 1,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(labelText: f.label, hintText: f.hint),
              ),
            ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: FilledButton(onPressed: busy ? null : _run, child: Text(busy ? 'Memproses...' : (a.quick ? 'Cek sekarang' : 'Jalankan'))),
            ),
            if (!a.quick) ...[
              const SizedBox(width: 10),
              OutlinedButton(onPressed: busy ? null : () => _quick('ping'), child: const Text('Tes koneksi')),
            ],
          ]),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(err, style: const TextStyle(color: C.bad))),
          if (out.isNotEmpty) SectionCard(child: SelectableText(out, style: mono)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- detail proses / riwayat
class RunScreen extends StatelessWidget {
  final String entryId;
  const RunScreen({super.key, required this.entryId});

  Future<void> _cancel(BuildContext context, HistoryEntry en) async {
    if (!await confirmDialog(context, 'Hentikan proses di VPS?')) return;
    final err = await JobManager.i.cancel(en);
    if (!context.mounted) return;
    toast(context, err ?? 'Perintah berhenti dikirim');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: JobManager.i,
      builder: (context, _) {
        final en = Store.find(entryId);
        if (en == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Riwayat')),
            body: const EmptyState(icon: Icons.search_off_rounded, title: 'Data tidak ditemukan', text: 'Riwayat ini sudah dihapus.'),
          );
        }
        final done = en.status == 'done';
        final finished = en.status != 'running';
        final live = JobManager.i.live[en.id] ?? '';
        final log = finished ? en.logTail : (JobManager.i.logs[en.id] ?? en.logTail);
        final color = statusColor(en.status);

        final children = <Widget>[
          Row(children: [
            Pill(statusLabel(en.status), color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                live.isNotEmpty && !finished ? live : '${fmtTime(en.startedAt)}  •  ${en.ip}  •  ${fmtDur(elapsed(en))}',
                style: const TextStyle(color: C.dim, fontSize: 12.5),
              ),
            ),
          ]),
          if (en.steps.isNotEmpty) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: done ? 1 : progressOf(en), minHeight: 6, color: color, backgroundColor: C.surfaceHi),
            ),
          ],
          SectionCard(
            child: Column(children: [for (final s in en.steps) StepRow(s)]),
          ),
        ];

        if (en.rows.isNotEmpty) {
          children.add(CredCard(
            rows: en.rows,
            title: done ? 'Data login (terverifikasi)' : 'Data login / kredensial',
            color: done ? C.ok : C.amber,
          ));
        }
        if (en.notes.isNotEmpty || en.warns.isNotEmpty) {
          children.add(SectionCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final n in en.notes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.check_rounded, size: 18, color: C.ok),
                    const SizedBox(width: 8),
                    Expanded(child: Text(n)),
                  ]),
                ),
              for (final w in en.warns)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.warning_amber_rounded, size: 18, color: C.amber),
                    const SizedBox(width: 8),
                    Expanded(child: Text(w, style: const TextStyle(color: C.amber))),
                  ]),
                ),
            ]),
          ));
        }
        if (en.failure != null && en.status != 'done') {
          children.add(SectionCard(
            border: C.bad.withAlpha(150),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.error_rounded, size: 18, color: C.bad),
                const SizedBox(width: 8),
                Text(en.status == 'cancelled' ? 'Dibatalkan' : 'Gagal', style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 6),
              SelectableText(en.failure!),
            ]),
          ));
        }

        children.add(Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Row(children: [
            const Icon(Icons.terminal_rounded, size: 18, color: C.rose),
            const SizedBox(width: 8),
            Expanded(child: Text(finished ? 'Logs installer (terakhir)' : 'Logs installer (langsung)', style: const TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w700, fontSize: 16))),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Salin log',
              icon: const Icon(Icons.copy_rounded, size: 18, color: C.dim),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: cleanLog(log)));
                toast(context, 'Log disalin');
              },
            ),
          ]),
        ));
        children.add(LogView(text: log, height: 360));

        if (!finished) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: C.bad, side: BorderSide(color: C.bad.withAlpha(120))),
              onPressed: () => _cancel(context, en),
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('Hentikan proses'),
            ),
          ));
        }
        children.add(const SizedBox(height: 28));

        return Scaffold(
          appBar: AppBar(title: Text(en.title, style: const TextStyle(fontSize: 17))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), children: children),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- tab proses
class ProcessPage extends StatelessWidget {
  final VoidCallback onMenu;
  const ProcessPage({super.key, required this.onMenu});

  Widget _jobCard(BuildContext context, HistoryEntry e) {
    final live = JobManager.i.live[e.id] ?? '';
    final log = JobManager.i.logs[e.id] ?? e.logTail;
    final cur = currentStep(e);
    final okN = e.steps.where((s) => s['status'] == 'ok' || s['status'] == 'skipped').length;
    final trouble = live.contains('terganggu') || live.contains('Timeout') || live.contains('Tidak bisa');
    return SectionCard(
      border: C.crimson.withAlpha(140),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: C.crimson)),
          const SizedBox(width: 10),
          Expanded(child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          Pill(fmtDur(elapsed(e)), C.amber),
        ]),
        const SizedBox(height: 6),
        Text(
          cur.isEmpty ? e.ip : '${e.ip}  •  $cur',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: C.dim, fontSize: 12.5),
        ),
        if (e.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progressOf(e), minHeight: 6, color: C.crimson, backgroundColor: C.surfaceHi),
          ),
          const SizedBox(height: 4),
          Text('$okN dari ${e.steps.length} langkah', style: const TextStyle(color: C.mute, fontSize: 11.5)),
        ],
        if (trouble) Padding(padding: const EdgeInsets.only(top: 6), child: Text(live, style: const TextStyle(color: C.amber, fontSize: 12))),
        const SizedBox(height: 10),
        LogView(text: log, height: 150),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(backgroundColor: C.surfaceHi, foregroundColor: C.cream),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RunScreen(entryId: e.id))),
              icon: const Icon(Icons.open_in_full_rounded, size: 18),
              label: const Text('Buka logs'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Hentikan',
            onPressed: () async {
              if (!await confirmDialog(context, 'Hentikan ${e.title} di VPS ${e.ip}?')) return;
              final err = await JobManager.i.cancel(e);
              if (context.mounted) toast(context, err ?? 'Perintah berhenti dikirim');
            },
            icon: const Icon(Icons.stop_circle_outlined, color: C.bad),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: JobManager.i,
      builder: (context, _) {
        final all = Store.history();
        final run = all.where((e) => e.running).toList();
        final recent = all.where((e) => !e.running).take(4).toList();
        if (run.isEmpty && recent.isEmpty) {
          return EmptyState(
            icon: Icons.terminal_rounded,
            title: 'Belum ada proses',
            text: 'Jalankan installer dari tab Menu. Semua proses dan lognya tampil di sini, bisa lebih dari satu sekaligus.',
            action: FilledButton(onPressed: onMenu, child: const Text('Buka menu')),
          );
        }
        final children = <Widget>[];
        if (run.isEmpty) {
          children.add(SectionCard(
            child: Row(children: [
              const Icon(Icons.bedtime_rounded, color: C.mute),
              const SizedBox(width: 12),
              const Expanded(child: Text('Tidak ada proses berjalan. Layanan latar belakang mati.', style: TextStyle(color: C.dim, height: 1.35))),
              TextButton(onPressed: onMenu, child: const Text('Mulai')),
            ]),
          ));
        } else {
          children.add(Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text('${run.length} proses berjalan', style: const TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.w700)),
          ));
          for (final e in run) {
            children.add(_jobCard(context, e));
          }
        }
        if (recent.isNotEmpty) {
          children.add(const Padding(
            padding: EdgeInsets.only(top: 24, left: 2),
            child: Text('Baru selesai', style: TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.w700)),
          ));
          for (final e in recent) {
            children.add(SectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RunScreen(entryId: e.id))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${fmtTime(e.startedAt)}  •  ${e.ip}', style: const TextStyle(color: C.dim, fontSize: 12)),
                      ]),
                    ),
                    Pill(statusLabel(e.status), statusColor(e.status)),
                  ]),
                ),
              ),
            ));
          }
        }
        children.add(const SizedBox(height: 24));
        return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 8), children: children);
      },
    );
  }
}

// ---------------------------------------------------------------- tab panel saya
class PanelItem {
  final HistoryEntry e;
  final String state; // aktif | proses | belum tuntas
  PanelItem(this.e, this.state);
}

/// Panel yang pernah dipasang lewat app ini, dihitung dari riwayat: untuk tiap IP,
/// kejadian install/uninstall terbaru yang menentukan apakah panelnya masih ada.
List<PanelItem> panelsFromHistory() {
  const inst = {'install_all', 'install_panel'};
  const uninst = {'uninstall_all', 'uninstall_panel'};
  final seen = <String>{};
  final out = <PanelItem>[];
  for (final e in Store.history()) {
    if (e.ip.isEmpty || seen.contains(e.ip)) continue;
    final isInst = inst.contains(e.kind);
    final isUn = uninst.contains(e.kind);
    if (!isInst && !isUn) continue;
    if (e.running) {
      if (isInst) out.add(PanelItem(e, 'proses'));
      seen.add(e.ip);
    } else if (e.status == 'done') {
      if (isInst) out.add(PanelItem(e, 'aktif'));
      seen.add(e.ip);
    } else if (isInst && e.rows.isNotEmpty) {
      out.add(PanelItem(e, 'belum tuntas'));
      seen.add(e.ip);
    }
  }
  return out;
}

class PanelPage extends StatelessWidget {
  final VoidCallback onProcess;
  const PanelPage({super.key, required this.onProcess});

  Widget _card(BuildContext context, PanelItem p) {
    final e = p.e;
    final color = p.state == 'aktif' ? C.ok : (p.state == 'proses' ? C.amber : C.bad);
    final main = e.rows.where((r) => r['k'] == 'Login panel' || r['k'] == 'Admin user').toList();
    final rest = e.rows.where((r) => !main.contains(r)).toList();
    final cek = actions.firstWhere((a) => a.id == 'cwings');
    final un = actions.firstWhere((a) => a.id == 'uninstall_all');

    List<Widget> rowsOf(List<Map<String, String>> rows) => [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                SizedBox(width: 96, child: Text(r['k'] ?? '', style: const TextStyle(color: C.dim, fontSize: 12.5))),
                Expanded(child: SelectableText(r['v'] ?? '', style: mono)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy_rounded, size: 18, color: C.dim),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: r['v'] ?? ''));
                    toast(context, '${r['k']} disalin');
                  },
                ),
              ]),
            ),
        ];

    return SectionCard(
      border: color.withAlpha(110),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withAlpha(34), borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.dns_rounded, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.ip, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('dipasang ${fmtTime(e.startedAt)}', style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          Pill(p.state, color),
        ]),
        const SizedBox(height: 10),
        ...rowsOf(main),
        if (rest.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              iconColor: C.rose,
              collapsedIconColor: C.dim,
              title: const Text('Data login lengkap', style: TextStyle(fontSize: 13.5, color: C.rose, fontWeight: FontWeight.w600)),
              children: rowsOf(rest),
            ),
          ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            onPressed: () => openAction(context, cek, onProcess, initial: {'ip': e.ip}),
            icon: const Icon(Icons.monitor_heart_rounded, size: 17),
            label: const Text('Cek Wings'),
          ),
          if (p.state != 'proses')
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), foregroundColor: C.bad),
              onPressed: () => openAction(context, un, onProcess, initial: {'ip': e.ip}),
              icon: const Icon(Icons.delete_sweep_rounded, size: 17),
              label: const Text('Uninstall'),
            ),
          if (p.state == 'proses')
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RunScreen(entryId: e.id))),
              icon: const Icon(Icons.terminal_rounded, size: 17),
              label: const Text('Lihat logs'),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: JobManager.i,
      builder: (context, _) {
        final list = panelsFromHistory();
        if (list.isEmpty) {
          return const EmptyState(
            icon: Icons.dns_rounded,
            title: 'Belum ada panel',
            text: 'Panel yang berhasil kamu pasang lewat app ini muncul di sini lengkap dengan data loginnya.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [for (final p in list) _card(context, p)],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- subdomain
class SubdomainPage extends StatefulWidget {
  const SubdomainPage({super.key});
  @override
  State<SubdomainPage> createState() => _SubdomainPageState();
}

class _SubdomainPageState extends State<SubdomainPage> {
  final name = TextEditingController();
  final ip = TextEditingController(text: Store.field('ip'));
  bool loading = true, configured = true, busy = false;
  String err = '', ok = '', cfgErr = '';
  List<String> domains = [];
  String? domain;
  List<Map<String, String>> records = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    name.dispose();
    ip.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final r = await api.post('subdomain', {'action': 'domains'});
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        loading = false;
        cfgErr = r.error;
      });
      return;
    }
    domains = ls(r.data['domains']);
    configured = r.data['configured'] == true && domains.isNotEmpty;
    domain = domains.isNotEmpty ? domains.first : null;
    setState(() => loading = false);
    if (configured) await _load();
  }

  Future<void> _load() async {
    if (domain == null) return;
    final r = await api.post('subdomain', {'action': 'list', 'domain': domain});
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        records = lm(r.data['records']);
        err = '';
      } else {
        err = r.error;
      }
    });
  }

  Future<void> _create() async {
    setState(() {
      busy = true;
      err = '';
      ok = '';
    });
    await Store.setField('ip', ip.text.trim());
    final r = await api.post('subdomain', {'action': 'create', 'domain': domain, 'name': name.text, 'ip': ip.text.trim()});
    if (!mounted) return;
    setState(() {
      busy = false;
      if (r.ok) {
        ok = 'Dibuat: ${r.data['name']} → ${r.data['content']}';
        name.clear();
      } else {
        err = r.error;
      }
    });
    if (r.ok) await _load();
  }

  Future<void> _delete(Map<String, String> rec) async {
    if (!await confirmDialog(context, 'Hapus ${rec['name']} ?')) return;
    final r = await api.post('subdomain', {'action': 'delete', 'domain': domain, 'id': rec['id']});
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        ok = 'Dihapus: ${r.data['name']}';
        err = '';
      } else {
        err = r.error;
      }
    });
    if (r.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: C.crimson));
    if (cfgErr.isNotEmpty) {
      return EmptyState(icon: Icons.wifi_off_rounded, title: 'Tidak bisa memuat', text: cfgErr, action: OutlinedButton(onPressed: () {
        setState(() {
          loading = true;
          cfgErr = '';
        });
        _init();
      }, child: const Text('Coba lagi')));
    }
    if (!configured) {
      return const EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Cloudflare belum diatur',
        text: 'Isi CF_API_TOKEN dan CF_DOMAIN di file .env website, lalu deploy ulang.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Domain'),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: domain,
              isExpanded: true,
              isDense: true,
              dropdownColor: C.surfaceHi,
              items: [for (final d in domains) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) {
                setState(() => domain = v);
                _load();
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(controller: name, autocorrect: false, decoration: const InputDecoration(labelText: 'Nama subdomain', hintText: 'panel')),
        const SizedBox(height: 10),
        TextField(controller: ip, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'IP VPS tujuan', hintText: '103.12.34.56')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton(onPressed: busy ? null : _create, child: Text(busy ? 'Membuat...' : 'Buat subdomain'))),
          const SizedBox(width: 10),
          OutlinedButton(onPressed: _load, child: const Icon(Icons.refresh_rounded)),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Dibuat sebagai DNS only (awan abu-abu), wajib untuk SSL panel dan Wings. Propagasi 1-5 menit.', style: TextStyle(color: C.mute, fontSize: 12, height: 1.4)),
        ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: const TextStyle(color: C.bad))),
        if (ok.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(ok, style: const TextStyle(color: C.ok))),
        SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Record A di domain ini', style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w700, fontSize: 15)),
            if (records.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Belum ada record A.', style: TextStyle(color: C.dim))),
            for (final rec in records)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SelectableText(rec['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${rec['content']}${rec['proxied'] == 'true' ? '  •  proxied' : ''}', style: const TextStyle(color: C.dim, fontSize: 12.5)),
                  Wrap(spacing: 4, children: [
                    TextButton(
                      onPressed: () {
                        Store.setField('domainpanel', rec['name'] ?? '');
                        toast(context, 'Dipakai sebagai domain panel');
                      },
                      child: const Text('Jadi domain panel'),
                    ),
                    TextButton(
                      onPressed: () {
                        Store.setField('domainnode', rec['name'] ?? '');
                        toast(context, 'Dipakai sebagai domain node');
                      },
                      child: const Text('Jadi domain node'),
                    ),
                    TextButton(onPressed: () => _delete(rec), child: const Text('Hapus', style: TextStyle(color: C.bad))),
                  ]),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- riwayat
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String filter = 'all';

  static const filters = {'all': 'Semua', 'running': 'Berjalan', 'done': 'Selesai', 'bad': 'Gagal'};

  bool _match(HistoryEntry e) {
    switch (filter) {
      case 'running':
        return e.status == 'running';
      case 'done':
        return e.status == 'done';
      case 'bad':
        return e.status == 'failed' || e.status == 'lost' || e.status == 'cancelled';
      default:
        return true;
    }
  }

  Future<void> _delete(HistoryEntry e) async {
    if (e.running) {
      toast(context, 'Proses masih berjalan. Hentikan dulu dari tab Proses.');
      return;
    }
    if (!await confirmDialog(context, 'Hapus riwayat "${e.title}"?\nData login yang tersimpan juga ikut terhapus.')) return;
    await Store.remove(e.id);
    if (mounted) setState(() {});
  }

  Future<void> _clear() async {
    if (!await confirmDialog(context, 'Hapus SEMUA riwayat? Proses yang masih berjalan tidak ikut dihapus.')) return;
    await Store.clearHistory();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: JobManager.i,
      builder: (context, _) {
        final all = Store.history();
        if (all.isEmpty) {
          return const EmptyState(icon: Icons.history_rounded, title: 'Belum ada riwayat', text: 'Setiap install dan uninstall tersimpan di sini, termasuk lognya, dan bisa dibuka kapan saja.');
        }
        final list = all.where(_match).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final k in filters.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filters[k]!),
                      selected: filter == k,
                      showCheckmark: false,
                      selectedColor: C.crimson.withAlpha(90),
                      backgroundColor: C.surface,
                      side: BorderSide(color: filter == k ? C.crimson : C.line),
                      labelStyle: TextStyle(color: filter == k ? Colors.white : C.dim, fontWeight: FontWeight.w600),
                      onSelected: (_) => setState(() => filter = k),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Text('Tidak ada yang cocok.', style: TextStyle(color: C.dim)))),
            for (final e in list) _entry(context, e),
            if (list.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextButton(onPressed: _clear, child: const Text('Hapus semua riwayat', style: TextStyle(color: C.mute))),
              ),
          ],
        );
      },
    );
  }

  Widget _entry(BuildContext context, HistoryEntry e) {
    final color = statusColor(e.status);
    final creds = [
      for (final r in e.rows)
        if (r['k'] == 'Login panel' || r['k'] == 'Admin user') '${r['k']}: ${r['v']}',
    ];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RunScreen(entryId: e.id))),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 4, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                    Pill(statusLabel(e.status), color),
                  ]),
                  const SizedBox(height: 4),
                  Text('${fmtTime(e.startedAt)}  •  ${e.ip}  •  ${fmtDur(elapsed(e))}', style: const TextStyle(color: C.dim, fontSize: 12)),
                  for (final c in creds) Padding(padding: const EdgeInsets.only(top: 3), child: Text(c, maxLines: 1, overflow: TextOverflow.ellipsis, style: mono.copyWith(fontSize: 11.5, color: C.cream))),
                  if (e.failure != null && e.status != 'done')
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text(e.failure!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.bad, fontSize: 12))),
                ]),
              ),
            ),
            IconButton(onPressed: () => _delete(e), icon: const Icon(Icons.delete_outline_rounded, size: 20, color: C.mute)),
          ]),
        ),
      ),
    );
  }
}
