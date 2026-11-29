import 'package:flutter/material.dart';
import 'api.dart';
import 'screens.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();

  // Server installer (Vercel) + server akun (auth-server): konstanta di api.dart menang, kalau kosong pakai yang tersimpan.
  api.baseUrl = fixServer(kServer.isNotEmpty ? kServer : Store.server);
  api.password = kAdminPassword.isNotEmpty ? kAdminPassword : Store.password;
  api.username = Store.username;
  api.session = Store.session;
  api.onSession = (s) => Store.setSession(s);
  var hintOpen = false; // polling 3 dtk sekali: jangan menumpuk layar peringatan
  api.onUnauthorized = () {
    if (hintOpen) return;
    hintOpen = true;
    navKey.currentState?.push(MaterialPageRoute(builder: (_) => const _ServerHint())).then((_) => hintOpen = false);
  };

  auth.baseUrl = fixServer(kAuthServer.isNotEmpty ? kAuthServer : Store.authServer);
  auth.token = Store.authToken;
  auth.onUnauthorized = () async {
    // sesi akun dicabut server (mis. password di-reset dari perangkat lain)
    JobManager.i.stop();
    await Store.signOut();
    auth.token = '';
    navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen(notice: 'Sesi berakhir, silakan masuk lagi.')),
      (r) => false,
    );
  };

  runApp(const DawzApp());
  // lanjutkan pemantauan job akun ini (kalau ada); layanan latar hanya menyala bila ada job berjalan
  if (Store.authToken.isNotEmpty) JobManager.i.start();
}

class DawzApp extends StatelessWidget {
  const DawzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navKey,
      title: 'DAWZ Installer',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Store.authToken.isNotEmpty ? const HomeScreen() : const LoginScreen(),
    );
  }
}

/// Muncul kalau server installer menolak password admin bawaan APK.
class _ServerHint extends StatelessWidget {
  const _ServerHint();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Server installer')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Server installer menolak akses. Periksa alamat server dan password admin, lalu coba lagi.', style: TextStyle(height: 1.45)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => showServerSettings(context), child: const Text('Buka pengaturan server')),
        ]),
      ),
    );
  }
}
