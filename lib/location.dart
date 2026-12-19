import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'services.dart';

/// Location for the institute: one position now, and a stream the app can
/// listen to while it is open. Permission is asked only when the student
/// actually opens a screen that needs it.
class Loc {
  static Future<String> request() async {
    try {
      final on = await Geolocator.isLocationServiceEnabled();
      if (!on) return 'Location service is off';
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.denied) return 'Location permission denied';
      if (p == LocationPermission.deniedForever) return 'Location blocked in settings';
      return 'ok';
    } catch (_) {
      return 'Location unavailable';
    }
  }

  static Future<Position?> now() async {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<bool> send(String studentId) async {
    final p = await now();
    if (p == null) return false;
    return Services.saveLocation(
      studentId: studentId,
      lat: p.latitude,
      lng: p.longitude,
    );
  }

  /// Starts a 30 second location stream that keeps running while the app is
  /// in the background, with the required foreground notification so Android
  /// does not kill it. Call stopStream() on logout.
  static StreamSubscription<Position>? _sub;

  static Future<void> startStream(String studentId) async {
    await stopStream();
    try {
      _sub = Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          intervalDuration: Duration(seconds: 30),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Sri Narayana Institute',
            notificationText: 'Location sharing is on',
            enableWakeLock: true,
          ),
        ),
      ).listen((p) {
        Services.saveLocation(
            studentId: studentId, lat: p.latitude, lng: p.longitude);
      });
    } catch (_) {}
  }

  static Future<void> stopStream() async {
    await _sub?.cancel();
    _sub = null;
  }
}
