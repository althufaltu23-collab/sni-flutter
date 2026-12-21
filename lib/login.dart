import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'home.dart';
import 'session.dart';
import 'skeleton.dart';
import 'package:local_auth/local_auth.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pin = TextEditingController();
  bool _hide = true;
  bool _busy = false;

  Future<void> _login() async {
    if (_id.text.trim().isEmpty || _pin.text.isEmpty) {
      _msg('Please enter both the Student ID and the PIN');
      return;
    }
    setState(() => _busy = true);
    final db = await Api.loadAll();
    if (!mounted) return;
    setState(() => _busy = false);

    // The student list being empty means the data never arrived - that is a
    // connection problem, not a wrong PIN. Saying "wrong PIN" here sent people
    // hunting for a password that was already correct.
    final list = (db['students'] as List?) ?? [];
    if (list.isEmpty) {
      final why = Api.lastError ?? Api.lastDetail ?? 'no response';
      _msg('Could not reach the server. Detail: $why');
      return;
    }

    final s = Api.findStudent(db, _id.text, _pin.text);
    if (s == null) {
      _msg('Student ID ya PIN galat hai');
      return;
    }
    await Session.save(_id.text.trim(), _pin.text);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => HomeScreen(student: s, db: db),
    ));
  }

  void _msg(String m) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }

  Widget _field({
    required TextEditingController c,
    required String hint,
    required IconData icon,
    bool secret = false,
    Widget? suffix,
  }) {
    return Container(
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
          icon: Icon(icon, color: Colors.white.withOpacity(0.75), size: 20),
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.62), fontSize: 15),
          border: InputBorder.none,
          suffixIcon: suffix,
        ),
      ),
    );
  }

  /// Sign in with the phone's own fingerprint or face, using the session
  /// already saved on this phone. Nothing is sent anywhere.
  Future<void> _fingerprint() async {
    try {
      final auth = LocalAuthentication();
      final can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!can) {
        _msg('This phone has no fingerprint set up');
        return;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Unlock Sri Narayana Institute',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
      );
      if (!ok || !mounted) return;
      // After a logout the normal session is gone, but the biometric copy is
      // kept on purpose, so the fingerprint still goes straight in.
      final saved = await Session.load() ?? await Session.loadBio();
      if (saved == null) {
        _msg('Turn on Biometric Login inside the app first');
        return;
      }
      final db = await Api.loadAll();
      final list = (db['students'] as List?) ?? [];
      if (list.isEmpty) {
        final why = Api.lastError ?? Api.lastDetail ?? 'no response';
        _msg('Could not reach the server. Detail: $why');
        return;
      }
      final s = Api.findStudentBySaved(db, saved[0], saved[1]);
      if (s == null || !mounted) {
        // The saved copy no longer matches the PIN on record - most often
        // because the PIN was changed after biometric was turned on.
        await Session.disableBio();
        _msg('The PIN has changed. Sign in with the PIN once, then turn on Biometric again.');
        return;
      }
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => HomeScreen(student: s, db: db)));
    } catch (e) {
      _msg('Fingerprint is not available on this phone');
    }
  }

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
          child: _busy
              ? const Skeleton(cards: 3)
              : SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 56, 26, 40),
            child: Column(
              children: [
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFFD4AF37), width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.30),
                        blurRadius: 26,
                        offset: const Offset(0, 10),
                      )
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.asset('assets/logo.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorBuilder: (_, __, ___) => Icon(
                              Icons.school_rounded,
                              size: 56,
                              color: T.navy)),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Parent & Student Portal',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 30),
                _field(
                  c: _id,
                  hint: 'Student ID',
                  icon: Icons.person_outline_rounded,
                ),
                _field(
                  c: _pin,
                  hint: 'PIN',
                  icon: Icons.lock_outline_rounded,
                  secret: true,
                  suffix: IconButton(
                    icon: Icon(
                      _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      color: Colors.white.withOpacity(0.7),
                      size: 20,
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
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
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.login_rounded, size: 19),
                                    SizedBox(width: 9),
                                    Text('Login',
                                        style: TextStyle(
                                            fontSize: 16, fontWeight: FontWeight.w800)),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Matched to the Login button height so the two sit level;
                    // IconButton on its own shrank it to a small square.
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: Material(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _fingerprint,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.28)),
                            ),
                            child: const Center(
                              child: Icon(Icons.fingerprint,
                                  color: Colors.white, size: 32),
                            ),
                          ),
                        ),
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
}
