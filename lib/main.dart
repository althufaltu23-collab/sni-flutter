import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'push.dart';
import 'services.dart';
import 'theme.dart';
import 'theme_live.dart';
import 'login.dart';
import 'home.dart';
import 'api.dart';
import 'session.dart';
import 'locale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The app must start even if Firebase or the saved theme cannot load, so
  // none of this is allowed to block or crash the first screen.
  try {
    await LiveTheme.load();
  } catch (_) {}
  runApp(const SniApp());
  // Firebase is set up after the first frame; a push that arrives later still
  // works, and a failure here never leaves a blank screen.
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);
    // Register the device as a guest right away so a phone that is not logged
    // in still receives institute-wide notices.
    await Push.boot();
    // Send anything the outbox kept while the server was refusing writes.
    Services.flushOutbox();
    Timer.periodic(const Duration(minutes: 3), (_) => Services.flushOutbox());
  } catch (_) {}
}

class SniApp extends StatelessWidget {
  const SniApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLang.notifier,
      builder: (_, locale, __) => MaterialApp(
        title: 'Sri Narayana Institute',
        debugShowCheckedModeBanner: false,
        theme: T.theme,
        locale: locale,
        home: const Splash(),
      ),
    );
  }
}

/// Startup screen: shows the institute mark, then either restores the last
/// session (so the user lands straight on Home) or opens the login page.
class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future.delayed(const Duration(milliseconds: 900));
    final saved = await Session.load();
    if (!mounted) return;
    if (saved != null) {
      final db = await Api.loadAll();
      if (!mounted) return;
      // No connection: keep the session and ask to retry. Never log out
      // just because the internet is down.
      if ((db['students'] as List?)?.isEmpty ?? true) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => const LoginScreen()));
        return;
      }
      final s = Api.findStudentBySaved(db, saved[0], saved[1]);
      if (!mounted) return;
      if (s != null) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => HomeScreen(student: s, db: db),
        ));
        return;
      }
      // The server answered and the PIN no longer matches: only then clear.
      await Session.clear();
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B3A5C),
      body: Stack(
        children: [
          // soft circles in the corners, as in the reference entrance
          Positioned(
            top: -120,
            right: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.045),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -90,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.045),
                shape: BoxShape.circle,
              ),
            ),
          ),
          // Positioned.fill matters: a plain child of a Stack is aligned to the
          // top-start corner and only takes its natural width, which is why the
          // logo and the title were pushed hard against the left edge.
          Positioned.fill(
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),
                // white rounded square holding the institute mark
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.18),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      )
                    ],
                  ),
                  child: Center(
                    child: Image.asset('assets/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.school_rounded,
                            size: 62,
                            color: T.navy)),
                  ),
                ),
                const SizedBox(height: 34),
                // Padded and fitted so the title can never run off the edge of
                // a narrow screen, which is what used to clip it on the left.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Sri Narayana Institute',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Student Portal',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.55),
                    fontSize: 13,
                    letterSpacing: 0.4,
                  ),
                ),
                const Spacer(flex: 3),
                Container(
                  width: 120,
                  height: 1,
                  color: Colors.white.withOpacity(0.22),
                ),
                const SizedBox(height: 16),
                Text(
                  'Initializing…',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.62),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

}
