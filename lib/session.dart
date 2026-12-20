import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

/// The session survives closing the app. It only ends when the user taps
/// Logout — never on back, never on app close.
class Session {
  static const _kId = 'sni_sid';

  /// Simple one-way mask so the raw PIN is never written to disk.
  static String _mask(String v) {
    var h = 0x811c9dc5;
    for (final r in v.runes) {
      h = (h ^ r) & 0xFFFFFFFF;
      h = (h * 16777619) & 0xFFFFFFFF;
    }
    return 'm\$' + h.toRadixString(16).padLeft(8, '0');
  }
  static const _kPin = 'sni_pin';

  static Future<void> save(String id, String pin) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kId, id);
      // Keep the same hash the app uses everywhere else, so restoring the
      // session can actually match it. Never the raw PIN.
      await p.setString(_kPin, Api.hashPin(pin));
    } catch (_) {}
  }

  static Future<List<String>?> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final id = p.getString(_kId);
      final pin = p.getString(_kPin);
      if (id == null || pin == null || id.isEmpty) return null;
      return [id, pin];
    } catch (_) {
      return null;
    }
  }

  /// Cleared on logout - the normal session.
  static Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kId);
      await p.remove(_kPin);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------
  // Biometric sign-in.
  //
  // This copy deliberately survives logout. A parent who logs out and then
  // taps the fingerprint button should go straight in, without typing the id
  // and PIN again. It is only written when biometric login is turned on, and
  // removed when it is turned off.
  // ---------------------------------------------------------------------
  static const _kBioId = 'sni_bio_id';
  static const _kBioPin = 'sni_bio_pin';

  static Future<void> enableBio(String id, String pin) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kBioId, id);
      // The student record stores the PIN already hashed. Hashing it a second
      // time produced a value that never matched, which is why biometric
      // turned itself off after the first logout.
      final stored = pin.startsWith('p1') && pin.length == 19
          ? pin
          : Api.hashPin(pin);
      await p.setString(_kBioPin, stored);
    } catch (_) {}
  }

  static Future<void> disableBio() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kBioId);
      await p.remove(_kBioPin);
    } catch (_) {}
  }

  static Future<bool> bioEnabled() async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getString(_kBioId) ?? '').isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>?> loadBio() async {
    try {
      final p = await SharedPreferences.getInstance();
      final id = p.getString(_kBioId);
      final pin = p.getString(_kBioPin);
      if (id == null || pin == null || id.isEmpty) return null;
      return [id, pin];
    } catch (_) {
      return null;
    }
  }
}
