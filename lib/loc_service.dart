import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'services.dart';

/// All-time student commute tracking that runs in its own background isolate,
/// so it keeps working with the app in the background, swiped away, killed, or
/// after the phone restarts.
///
/// Rules from the institute:
///   - a permanent device id identifies the phone, separate from the student id
///   - it keeps running after logout; only the login flag changes
///   - points are queued offline and sent when the internet returns
///   - every point carries lat, lng, speed, accuracy, battery and the time
class LocService {
  static const _ch = 'institute_safety_channel';
  static const _kDev = 'device_uuid';
  static const _kStudent = 'student_id';
  static const _kLogged = 'is_logged_in';
  static const _kQueue = 'offline_gps_queue';

  static Future<void> deviceId() async {
    final p = await SharedPreferences.getInstance();
    if (p.getString(_kDev) == null) {
      await p.setString(_kDev, const Uuid().v4());
    }
  }

  /// Call at app start, before anyone logs in.
  static Future<String> initializeAndStart() async {
    await deviceId();

    // Android needs the channel to exist before startForeground, otherwise the
    // service start throws and takes the whole app down with it.
    try {
      final android = AndroidFlutterLocalNotificationsPlugin();
      await android.createNotificationChannel(const AndroidNotificationChannel(
        _ch,
        'Location sharing',
        description: 'Keeps the student location reporting running.',
        importance: Importance.low,
      ));
    } catch (_) {}

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) return 'Location permission denied';
    if (perm == LocationPermission.deniedForever) return 'Location blocked in settings';
    if (perm == LocationPermission.whileInUse) {
      // Ask a second time for "Allow all the time".
      perm = await Geolocator.requestPermission();
    }

    final service = FlutterBackgroundService();
    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStartBackgroundService,
        autoStart: true,
        autoStartOnBoot: true,
        isForegroundMode: true,
        notificationChannelId: _ch,
        initialNotificationTitle: 'Sri Narayana Institute',
        initialNotificationContent: 'Location sharing is on',
        // Must match android:foregroundServiceType in the manifest, or Android
        // 14+ throws when the service starts and the app dies on launch.
        foregroundServiceTypes: [
          AndroidForegroundType.location,
          AndroidForegroundType.dataSync,
        ],
      ),
      iosConfiguration: IosConfiguration(
        autoStart: true,
        onForeground: onStartBackgroundService,
        onBackground: onIosBackground,
      ),
    );
    await service.startService();
    return 'ok';
  }

  static Future<void> onStudentLogin(String studentId) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kStudent, studentId);
    await p.setBool(_kLogged, true);
  }

  /// Logout does NOT stop the service and does not forget which student the
  /// phone belongs to; it only marks the phone as logged out.
  static Future<void> onStudentLogout() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLogged, false);
  }

  static Future<int> queued() async {
    final p = await SharedPreferences.getInstance();
    return (jsonDecode(p.getString(_kQueue) ?? '[]') as List).length;
  }

  static Future<int> flushNow() => _flushQueue();
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  return true;
}

/// The 24/7 loop. Runs in its own isolate.
@pragma('vm:entry-point')
void onStartBackgroundService(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  service.on('stop').listen((_) => service.stopSelf());

  Timer.periodic(const Duration(seconds: 20), (_) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dev = prefs.getString('device_uuid') ?? 'unknown';
      final sid = prefs.getString('student_id');
      final logged = prefs.getBool('is_logged_in') ?? false;

      int battery = 0;
      try { battery = await Battery().batteryLevel; } catch (_) {}

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      final point = {
        'device_uuid': dev,
        'student_id': sid,
        'is_logged_in': logged,
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'speed_kmh': (pos.speed * 3.6).toStringAsFixed(1),
        'accuracy': pos.accuracy,
        'battery': battery,
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      };

      // Try to send at once; if that fails keep it for later.
      final sent = await Services.saveLocationRaw(point);

      // Keep the newest position on the student record too, so a parent who
      // signs in on another phone sees where the child is right now.
      if (sid != null && sid.isNotEmpty) {
        await Services.saveStudentLastPoint(sid, pos.latitude, pos.longitude);
      }
      if (sent) {
        await _flushQueue();
      } else {
        final q = jsonDecode(prefs.getString('offline_gps_queue') ?? '[]') as List;
        q.add(point);
        if (q.length > 2000) q.removeRange(0, q.length - 2000);
        await prefs.setString('offline_gps_queue', jsonEncode(q));
      }

      service.invoke('update', {
        'queued': (jsonDecode(prefs.getString('offline_gps_queue') ?? '[]') as List).length,
      });
    } catch (_) {
      // Keep going: a failed fix must never stop the loop.
    }
  });
}

/// Send everything that piled up while the phone was offline.
Future<int> _flushQueue() async {
  try {
    final conn = await Connectivity().checkConnectivity();
    if (conn.contains(ConnectivityResult.none)) return 0;
    final prefs = await SharedPreferences.getInstance();
    final q = jsonDecode(prefs.getString('offline_gps_queue') ?? '[]') as List;
    if (q.isEmpty) return 0;
    final done = <int>[];
    for (var i = 0; i < q.length; i++) {
      final ok = await Services.saveLocationRaw(Map<String, dynamic>.from(q[i] as Map));
      if (ok) done.add(i);
    }
    for (final i in done.reversed) { q.removeAt(i); }
    await prefs.setString('offline_gps_queue', jsonEncode(q));
    return done.length;
  } catch (_) {
    return 0;
  }
}
