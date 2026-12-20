import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Api {
  /// Set when the last load failed, so screens can show a real message.
  static String? lastError;

  static const base =
      'https://firestore.googleapis.com/v1/projects/sri-narayana-institute/databases/(default)/documents';
  static const key = 'AIzaSyBXY9zLxiiJymCQycZwfX9ZnAGWl5OtcZQ';

  /// The institute's own lock. The old app stores every document as
  /// 'SNI1:' + base64( JSON XOR 'sni2026lock' ). Both apps must use it or the
  /// data cannot be read.
  static const _lock = 'sni2026lock';

  static String unseal(String v) {
    if (!v.startsWith('SNI1:')) return v;
    final o = utf8.decode(base64Decode(v.substring(5)));
    // Some documents are plain JSON, some are locked. Try plain first.
    if (o.trimLeft().startsWith('{')) return o;
    final b = StringBuffer();
    for (var i = 0; i < o.length; i++) {
      b.writeCharCode(o.codeUnitAt(i) ^ _lock.codeUnitAt(i % _lock.length));
    }
    return b.toString();
  }

  static String seal(String json) {
    final b = StringBuffer();
    for (var i = 0; i < json.length; i++) {
      b.writeCharCode(json.codeUnitAt(i) ^ _lock.codeUnitAt(i % _lock.length));
    }
    return 'SNI1:' + base64Encode(utf8.encode(b.toString()));
  }

  static const _kCache = 'sni_offline_cache';

  static Future<void> _saveCache(Map<String, dynamic> d) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kCache, jsonEncode(d));
      await p.setString('${_kCache}_at', DateTime.now().toIso8601String());
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> _cached() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kCache);
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// When the phone last managed to reach the server.
  static Future<String?> cachedAt() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString('${_kCache}_at');
    } catch (_) {
      return null;
    }
  }

  /// Last transport-level detail, so a failed load can say what actually went
  /// wrong instead of a generic message.
  static String? lastDetail;

  static Future<Map<String, dynamic>> _doc(String path) async {
    final uri = Uri.parse('$base/$path?key=$key');
    final http.Response r;
    try {
      r = await http.get(uri).timeout(const Duration(seconds: 25));
    } catch (e) {
      lastDetail = 'network: ${e.runtimeType}';
      rethrow;
    }
    if (r.statusCode != 200) {
      lastDetail = 'HTTP ${r.statusCode}: ${r.body.length > 160 ? r.body.substring(0, 160) : r.body}';
      return {};
    }
    lastDetail = 'HTTP 200';
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final fields = (j['fields'] as Map?) ?? {};
    final data = (fields['data'] as Map?)?['stringValue'] as String?;
    if (data == null || data.isEmpty) return {};
    try {
      return jsonDecode(unseal(data)) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }


  /// The PIN stored in Firebase is hashed, not plain text. This reproduces the
  /// institute's own hash exactly (p1$ + 16 hex), including the 32-bit signed
  /// step and the double-precision multiply that JavaScript performs.
  static int _s32(int x) {
    x &= 0xFFFFFFFF;
    return x >= 0x80000000 ? x - 0x100000000 : x;
  }

  static String hashPin(String pin) {
    int h1 = 0x811c9dc5;
    int h2 = 0x01000193;
    for (final r in pin.runes) {
      h1 = _s32(h1) ^ r;
      h1 = (s32d(h1) * 16777619.0).toInt() & 0xFFFFFFFF;
      h2 = ((h2 << 5) + h2 + r) & 0xFFFFFFFF;
    }
    String hx(int v) => v.toRadixString(16).padLeft(8, '0');
    return 'p1\$' + hx(h1) + hx(h2);
  }

  static double s32d(int x) => _s32(x).toDouble();

  /// Returns the decoded app database: students, institute, content.
  /// Loads everything. If the network or the daily Firestore quota fails, the
  /// last copy saved on this phone is returned instead, so the app keeps
  /// working offline and the data comes back by itself once the limit resets.
  static Future<Map<String, dynamic>> loadAll() async {
    lastError = null;
    final out = <String, dynamic>{};
    try {
      // Order matters. The content document carries a legacy 'students' key
      // that is empty now, so loading it after the students document used to
      // overwrite the real list with []. Load content first, then the
      // dedicated documents, so the authoritative values win.
      final inst = await _doc('snisync/institute');
      out.addAll(inst);
      final content = await _doc('snisync/content');
      out.addAll(content);
      final st = await _doc('snisync/students');
      if (st['students'] is List) out['students'] = st['students'];
      if (!out.containsKey('students') || (out['students'] as List).isEmpty) {
        lastError = 'Could not load student records (${lastDetail ?? "no response"})';
        final cached = await _cached();
        if (cached != null) return cached;
        return out;
      }
      // Keep a copy on the phone for the next time there is no connection.
      await _saveCache(out);
    } catch (e) {
      lastError = 'No connection: $e (${lastDetail ?? ""})';
      final cached = await _cached();
      if (cached != null) return cached;
    }
    return out;
  }

  /// Student login: id + pin. PIN may be letters or digits, any length.
  static bool _isHashed(String s) => s.startsWith('p1') && s.length == 19;

  /// Find a student using the PIN hash we stored at login.
  static Map<String, dynamic>? findStudentBySaved(
      Map<String, dynamic> db, String id, String savedHash) {
    for (final s in (db['students'] as List? ?? [])) {
      if (s is! Map) continue;
      if ('${s['id']}'.trim().toUpperCase() != id.trim().toUpperCase()) continue;
      final stored = '${s['pin'] ?? ''}'.trim();
      final h = _isHashed(stored) ? stored : hashPin(stored);
      if (h == savedHash) return Map<String, dynamic>.from(s);
    }
    return null;
  }

  static Map<String, dynamic>? findStudent(
      Map<String, dynamic> db, String id, String pin) {
    final list = (db['students'] as List?) ?? [];
    for (final s in list) {
      if (s is! Map) continue;
      final sid = '${s['id'] ?? ''}'.trim().toUpperCase();
      if (sid != id.trim().toUpperCase()) continue;
      final stored = '${s['pin'] ?? ''}'.trim();
      final typed = pin.trim();
      final ok = stored.startsWith('p1\$')
          ? stored == hashPin(typed)
          : stored == typed;
      if (ok) return Map<String, dynamic>.from(s);
    }
    return null;
  }
}
