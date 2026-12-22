import 'dart:async';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'theme.dart';
import 'push.dart';
import 'services.dart';
import 'admin.dart';
import 'api.dart';
import 'session.dart';

/// Separate admin app entry point.
/// Built as its own APK so teachers and admins never see the student portal.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The admin app never started push, so the office received nothing when a
  // parent wrote in. Boot it and register this phone as ADMIN.
  try {
    await Push.boot();
    // Send anything the outbox kept while the server was refusing writes.
    Services.flushOutbox();
    Timer.periodic(const Duration(minutes: 3), (_) => Services.flushOutbox());
    await Push.bind('', 'ADMIN');
  } catch (_) {}
  runApp(const SniAdminApp());
}

class SniAdminApp extends StatelessWidget {
  const SniAdminApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sri Narayana Institute Admin',
      debugShowCheckedModeBanner: false,
      theme: T.theme,
      home: const AdminGate(),
    );
  }
}


/// Decides on launch whether the office is already signed in.
///
/// The admin app used to open straight on the login form every time, so
/// closing and reopening it - or the phone reclaiming memory - looked exactly
/// like being logged out without ever tapping Logout.
class AdminGate extends StatefulWidget {
  const AdminGate({super.key});
  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final saved = await Session.load();
    if (saved == null) {
      if (mounted) {
        Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const AdminLogin()));
      }
      return;
    }
    final db = await Api.loadAll();
    final teachers = ((db['teachers'] as List?) ?? []);
    Map<String, dynamic>? found;
    for (final t in teachers) {
      if (t is! Map) continue;
      if ('${t['id'] ?? ''}'.trim().toUpperCase() ==
          saved[0].trim().toUpperCase()) {
        final stored = '${t['pin'] ?? ''}'.trim();
        final h = stored.startsWith('p1\$') ? stored : Api.hashPin(stored);
        if (h == saved[1]) {
          found = Map<String, dynamic>.from(t);
          break;
        }
      }
    }
    if (!mounted) return;
    if (found == null) {
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AdminLogin()));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => AdminScreen(teacher: found!, db: db)));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: Color(0xFF1B3A5C),
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
}

class AdminLogin extends StatefulWidget {
  const AdminLogin({super.key});
  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final _id = TextEditingController();
  final _pin = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    final db = await Api.loadAll();
    if (!mounted) return;
    setState(() => _busy = false);
    final teachers = ((db['teachers'] as List?) ?? []);
    Map<String, dynamic>? found;
    for (final t in teachers) {
      if (t is! Map) continue;
      if ('${t['id'] ?? ''}'.trim().toUpperCase() == _id.text.trim().toUpperCase() &&
          (() {
            final stored = '${t['pin'] ?? ''}'.trim();
            final typed = _pin.text.trim();
            return stored.startsWith('p1\$')
                ? stored == Api.hashPin(typed)
                : stored == typed;
          })()) {
        found = Map<String, dynamic>.from(t);
        break;
      }
    }
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Admin ID ya PIN galat hai'),
          behavior: SnackBarBehavior.floating));
      return;
    }
    // Remember this login, so closing the app does not sign the office out.
    await Session.save(_id.text.trim(), _pin.text.trim());
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => AdminScreen(teacher: found!, db: db)));
  }

  Widget _f(TextEditingController c, String hint, {bool secret = false, Widget? suffix}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.22)),
        ),
        child: TextField(
          controller: c,
          obscureText: secret ? _hide : false,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            icon: const Icon(Icons.lock_outline, color: Colors.white70, size: 20),
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white60, fontSize: 15),
            border: InputBorder.none,
            suffixIcon: suffix,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A5578), Color(0xFF2C4566), Color(0xFF1E3550)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 64, 26, 40),
            child: Column(
              children: [
                Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: const Color(0xFFD4AF37), width: 3),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.30),
                          blurRadius: 26,
                          offset: const Offset(0, 10))
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(23),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.asset('assets/logo.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorBuilder: (_, __, ___) => const Icon(
                              Icons.admin_panel_settings_rounded,
                              size: 52,
                              color: T.navy)),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text('Admin Portal',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('Sri Narayana Institute',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75), fontSize: 13)),
                const SizedBox(height: 30),
                _f(_id, 'Admin ID'),
                _f(_pin, 'PIN',
                    secret: true,
                    suffix: IconButton(
                      icon: Icon(
                          _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: Colors.white70,
                          size: 20),
                      onPressed: () => setState(() => _hide = !_hide),
                    )),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1E3550),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Login',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 64,
                      width: 64,
                      child: OutlinedButton(
                        onPressed: _busy ? null : _fingerprint,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: Colors.white.withOpacity(0.45)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Icon(Icons.fingerprint,
                            color: Colors.white, size: 34),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fingerprint sign-in for the office, the same way the student app does it.
  Future<void> _fingerprint() async {
    try {
      final auth = LocalAuthentication();
      final can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!can) {
        _snack('This phone has no fingerprint set up');
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Unlock Sri Narayana Institute Admin',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
      );
      if (!ok || !mounted) return;
      final saved = await Session.load() ?? await Session.loadBio();
      if (saved == null) {
        _snack('Turn on Biometric Login inside the app first');
        return;
      }
      final db = await Api.loadAll();
      final teachers = ((db['teachers'] as List?) ?? []);
      Map<String, dynamic>? found;
      for (final t in teachers) {
        if (t is! Map) continue;
        if ('${t['id'] ?? ''}'.trim().toUpperCase() != saved[0].toUpperCase()) continue;
        final stored = '${t['pin'] ?? ''}'.trim();
        final h = (stored.startsWith('p1') && stored.length == 19)
            ? stored
            : Api.hashPin(stored);
        if (h == saved[1]) found = Map<String, dynamic>.from(t);
        break;
      }
      if (!mounted) return;
      if (found == null) {
        _snack('The Admin ID or PIN has changed. Please sign in with the PIN.');
        return;
      }
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => AdminScreen(teacher: found!, db: db)));
    } catch (_) {
      _snack('Fingerprint is not available on this phone');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
}
