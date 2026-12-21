import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services.dart';

/// Real FCM push that survives every state.
///
/// Design rules, all from the institute's brief:
///   - The worker sends DATA-ONLY messages, so the app decides what to show and
///     the message still arrives when the app is closed or killed.
///   - The device token is NEVER deleted on logout. It is kept as a guest and
///     subscribed to a general topic, so a logged-out phone still gets
///     institute-wide notices.
///   - On login the same token is bound to the student id; on logout it is
///     unbound but kept alive.
///   - On open, the app pulls anything it missed.
class Push {
  static String? token;
  static bool ready = false;
  static String lastMessage = '';
  static String lastBody = '';
  static void Function(String title, String body)? onForeground;

  static const _chId = 'sni_alerts';
  static const _chName = 'Sri Narayana Institute';
  static const _kToken = 'sni_fcm_token';
  static const _kBound = 'sni_fcm_bound';

  static final _local = FlutterLocalNotificationsPlugin();

  static Future<void> _setupLocal() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _local.initialize(const InitializationSettings(android: android, iOS: ios));
    final a = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await a?.createNotificationChannel(const AndroidNotificationChannel(
        _chId, _chName, importance: Importance.high));
  }

  static Future<void> _show(String title, String body) async {
    try {
      await _local.show(
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title,
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails(_chId, _chName,
                importance: Importance.high, priority: Priority.high),
            iOS: DarwinNotificationDetails(),
          ));
    } catch (_) {}
  }

  /// Call once at startup, before anyone logs in.
  static Future<void> boot() async {
    try {
      await Firebase.initializeApp();
      await _setupLocal();
      ready = true;

      final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      token = await FirebaseMessaging.instance.getToken() ??
          (await SharedPreferences.getInstance()).getString(_kToken);
      if (token != null) {
        final p = await SharedPreferences.getInstance();
        await p.setString(_kToken, token!);
      }

      // Register as a guest straight away so a logged-out phone still gets
      // institute-wide notices.
      if (token != null) {
        final p = await SharedPreferences.getInstance();
        final bound = p.getString(_kBound);
        await Services.registerPush(
            studentId: bound ?? '', token: token!, cls: 'ALL');
      }

      FirebaseMessaging.instance.onTokenRefresh.listen((t) async {
        token = t;
        final p = await SharedPreferences.getInstance();
        await p.setString(_kToken, t);
        await Services.registerPush(
            studentId: p.getString(_kBound) ?? '', token: t, cls: 'ALL');
      });

      // Foreground: show a banner ourselves, Android does not.
      FirebaseMessaging.onMessage.listen((m) {
        final title = m.data['title'] ?? m.notification?.title ?? 'Sri Narayana Institute';
        final body = m.data['body'] ?? m.notification?.body ?? '';
        lastMessage = title;
        lastBody = body;
        _show(title, body);
        onForeground?.call(title, body);
      });
    } catch (_) {
      ready = false;
    }
  }

  /// Bind this phone's token to a student after login.
  static Future<void> bind(String studentId, String cls) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kBound, studentId);
      // Kept so the phone can keep receiving this class's notices after the
      // student logs out, which the institute asked for.
      if (cls.isNotEmpty) await p.setString('sni_bound_cls', cls);
      token ??= await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await Services.registerPush(
          studentId: studentId.isEmpty ? '' : 'STU:$studentId',
          token: token!,
          cls: cls);
    } catch (_) {}
  }

  /// On logout the token stays alive; it is only unbound from the student so
  /// the next person on this phone does not receive that student's messages.
  /// On logout the token stays alive and stays registered for the class this
  /// phone was last used with, so notices keep arriving outside the app and
  /// after logout. It is only unbound from the individual student, so the next
  /// child on a shared phone does not see the previous one's private records.
  static Future<void> unbind(String studentId) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kBound);
      if (studentId.isNotEmpty) await Services.unregisterPush(studentId);
      token ??= await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await Services.registerPush(studentId: '', token: token!, cls: 'ALL');
        final cls = p.getString('sni_bound_cls') ?? '';
        if (cls.isNotEmpty && cls != 'ALL' && cls != 'ADMIN') {
          // A second registration under the class keeps class-wide notices
          // flowing to a logged-out phone.
          await Services.registerPush(
              studentId: 'cls_$cls', token: token!, cls: cls);
        }
      }
    } catch (_) {}
  }

  /// Pull anything missed while the phone was off or restricted.
  static Future<int> syncMissed() async {
    try {
      final raw = await Services.pullMissedNotifs();
      return raw;
    } catch (_) {
      return 0;
    }
  }
}

/// Runs when a push arrives with the app closed or killed. Data-only payloads
/// wake this isolate, so the message is stored and a local banner is shown.
@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage m) async {
  try {
    await Firebase.initializeApp();
    final d = m.data;
    final title = d['title'] ?? 'Sri Narayana Institute';
    final body = d['body'] ?? '';
    final action = d['actionType'] ?? '';
    final payload = d['payload'] ?? '';

    final p = await SharedPreferences.getInstance();

    // A message meant for one signed-in student must not be shown on a phone
    // that is logged out, or to whoever logs in next.
    final bound = p.getString('sni_fcm_bound');
    if (d['requireAuth'] == 'true' && (bound == null || bound.isEmpty)) return;

    if (body.isEmpty) return;

    // Store it so the app can list it and count it on the bell.
    final list = jsonDecode(p.getString('sni_missed') ?? '[]') as List;
    list.add({
      'ti': title,
      'm': body,
      'act': action,
      'pl': payload,
      't': DateTime.now().millisecondsSinceEpoch,
    });
    if (list.length > 100) list.removeRange(0, list.length - 100);
    await p.setString('sni_missed', jsonEncode(list));

    // Show it ourselves: a data-only message never draws a banner on its own.
    try {
      final bg = FlutterLocalNotificationsPlugin();
      await bg.show(
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title,
          body,
          const NotificationDetails(
            android: AndroidNotificationDetails('sni_alerts',
                'Sri Narayana Institute',
                importance: Importance.max, priority: Priority.high),
            iOS: DarwinNotificationDetails(),
          ));
    } catch (_) {}
  } catch (_) {}
}
