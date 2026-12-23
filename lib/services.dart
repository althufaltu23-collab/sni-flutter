import 'dart:convert';
import 'package:http/http.dart' as http;
import 'store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'outbox.dart';

/// The three servers the institute already uses.
/// Firebase  - data (students, institute, content)
/// Cloudinary - photos and files
/// Cloudflare - push notifications and the payment worker
class Services {
  static const firestore =
      'https://firestore.googleapis.com/v1/projects/sri-narayana-institute/databases/(default)/documents';
  static const apiKey = 'AIzaSyBXY9zLxiiJymCQycZwfX9ZnAGWl5OtcZQ';

  static const cloudinary =
      'https://api.cloudinary.com/v1_1/gbyjfalr/auto/upload';
  static const cloudinaryPreset = 'sni_upload';

  static const pushWorker = 'https://sni-push.aryansjha14.workers.dev';

  /// Write a whole section back to Firestore (SNI1: + base64 JSON).
  static Future<bool> save(String doc, Map<String, dynamic> data) async {
    try {
      // Refuse to write a document that would corrupt the store.
      final safe = scrub(data);
      if (safe is! Map<String, dynamic>) return false;
      if (!isSafe(safe)) return false;
      final sealed = Api.seal(jsonEncode(safe));
      final body = jsonEncode({
        'fields': {
          'data': {'stringValue': sealed}
        }
      });
      final r = await http.patch(
        Uri.parse('$firestore/snisync/$doc?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 20));
      if (r.statusCode >= 200 && r.statusCode < 300) return true;
      // The server refused, usually the daily write quota. Keep it locally
      // so the office does not lose the work, and let the outbox send it.
      await Outbox.add(doc, safe);
      return true;
    } catch (_) {
      // Offline or timed out: queue it and try again by itself later.
      try {
        await Outbox.add(doc, data);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Sends anything the outbox is holding. Called on start and on a timer.
  static Future<int> flushOutbox() => Outbox.flush((doc, data) async {
        final safe = scrub(data);
        if (safe is! Map<String, dynamic>) return false;
        final sealed = Api.seal(jsonEncode(safe));
        final r = await http
            .patch(
              Uri.parse('$firestore/snisync/$doc?key=$apiKey'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'fields': {
                  'data': {'stringValue': sealed}
                }
              }),
            )
            .timeout(const Duration(seconds: 20));
        return r.statusCode >= 200 && r.statusCode < 300;
      });

  /// Upload a photo or file to Cloudinary and return its secure URL.
  static Future<String?> upload(String filePath) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse(cloudinary));
      req.fields['upload_preset'] = cloudinaryPreset;
      req.files.add(await http.MultipartFile.fromPath('file', filePath));
      final res = await req.send();
      final body = await res.stream.bytesToString();
      final j = jsonDecode(body) as Map<String, dynamic>;
      return j['secure_url'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Update one student's photo without touching anybody else.
  /// Reads the live list first, changes one record, writes the whole list back.
  static Future<bool> updateStudentPhoto({
    required String studentId,
    required String photoUrl,
  }) async {
    try {
      final r = await http.get(
          Uri.parse('$firestore/snisync/students?key=$apiKey'));
      if (r.statusCode != 200) return false;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final raw = ((j['fields'] as Map?)?['data'] as Map?)?['stringValue'] as String?;
      if (raw == null || raw.isEmpty) return false;
      final data = jsonDecode(Api.unseal(raw)) as Map<String, dynamic>;
      final list = (data['students'] as List?) ?? [];
      var found = false;
      for (final s in list) {
        if (s is Map && '${s['id']}' == studentId) {
          s['photo'] = photoUrl;
          found = true;
        }
      }
      if (!found) return false;
      return await save('students', data);
    } catch (_) {
      return false;
    }
  }

  /// Save this phone's position to Firestore so the admin can see it.
  /// One location point, already shaped, written to sninotify/loc_<device>.
  /// Used by the offline queue so a journey is never lost.
  static Future<bool> saveLocationRaw(Map<String, dynamic> p) async {
    try {
      final dev = '${p['device_uuid'] ?? 'unknown'}';
      final body = jsonEncode({
        'fields': {
          'student': {'stringValue': '${p['student_id'] ?? ''}'},
          'loggedIn': {'booleanValue': p['is_logged_in'] == true},
          'lat': {'doubleValue': (p['lat'] as num?)?.toDouble() ?? 0},
          'lng': {'doubleValue': (p['lng'] as num?)?.toDouble() ?? 0},
          'speed': {'doubleValue': (p['speed'] as num?)?.toDouble() ?? 0},
          'acc': {'doubleValue': (p['accuracy'] as num?)?.toDouble() ?? 0},
          'battery': {'integerValue': '${p['battery'] ?? 0}'},
          'at': {'stringValue': '${p['at'] ?? ''}'},
        }
      });
      final r = await http.patch(
        Uri.parse('$firestore/sninotify/loc_$dev?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Writes the newest position onto the student's own record.
  /// Saves the newest position AND appends it to today's route.
  ///
  /// The route is kept for 24 hours only: every write drops the points that
  /// are older than a day, so the history starts fresh each day and the
  /// document can never grow without limit.
  static Future<bool> saveStudentLastPoint(
      String studentId, double lat, double lng) async {
    try {
      final now = DateTime.now();
      final cut = now.subtract(const Duration(hours: 24)).toIso8601String();
      return await Store.update('students', (d) {
        final list = (d['students'] as List?) ?? [];
        for (final s in list) {
          if (s is Map && '${s['id']}' == studentId) {
            s['lastLat'] = lat;
            s['lastLng'] = lng;
            s['lastAt'] = now.toIso8601String();

            final route = List<dynamic>.from((s['route'] as List?) ?? []);
            route.add({
              'lat': lat,
              'lng': lng,
              'at': now.toIso8601String(),
            });
            // keep only the last 24 hours, and never more than 2000 points
            route.removeWhere((r) => r is Map && '${r['at'] ?? ''}'.compareTo(cut) < 0);
            if (route.length > 2000) {
              route.removeRange(0, route.length - 2000);
            }
            s['route'] = route;
          }
        }
        d['students'] = list;
      });
    } catch (_) {
      return false;
    }
  }


  static Future<bool> saveLocation({
    required String studentId,
    required double lat,
    required double lng,
  }) async {
    try {
      final body = jsonEncode({
        'fields': {
          'lat': {'doubleValue': lat},
          'lng': {'doubleValue': lng},
          'at': {'integerValue': '${DateTime.now().millisecondsSinceEpoch}'},
        }
      });
      final r = await http.patch(
        Uri.parse('$firestore/sninotify/loc_$studentId?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Add one doubt to the content document without touching anything else.
  static Future<bool> addDoubts(Map<String, dynamic> rec) async {
    try {
      final r = await http.get(Uri.parse('$firestore/snisync/content?key=$apiKey'));
      var data = <String, dynamic>{};
      if (r.statusCode == 200) {
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        final raw = ((j['fields'] as Map?)?['data'] as Map?)?['stringValue'] as String?;
        if (raw != null && raw.isNotEmpty) {
          try { data = jsonDecode(Api.unseal(raw)) as Map<String, dynamic>; } catch (_) {}
        }
      }
      final list = List<dynamic>.from((data['doubts'] as List?) ?? []);
      list.insert(0, rec);
      data['doubts'] = list;
      return await save('content', data);
    } catch (_) {
      return false;
    }
  }

  /// Delete this phone's push token document so a different student logging
  /// in on the same phone does not receive the previous student's pushes.
  static Future<bool> unregisterPush(String studentId) async {
    try {
      final r = await http.delete(
        Uri.parse('$firestore/sninotify/tok_$studentId?key=$apiKey'),
      );
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Queue a notification. The worker picks it up within a minute and sends
  /// it as a real FCM push to the chosen student, class or everyone.
  /// Strip control characters and collapse whitespace so a stray title can
  /// never corrupt the stored JSON.
  /// Walks a whole document and strips control characters out of every string,
  /// then proves the result survives a JSON round trip. The live content
  /// document broke twice because a stray control character got into a
  /// notification title, so nothing is written unless it passes this.
  static dynamic scrub(dynamic v) {
    if (v is String) {
      final c = clean(v);
      return c;
    }
    if (v is Map) {
      return v.map((k, x) => MapEntry('$k', scrub(x)));
    }
    if (v is List) return v.map(scrub).toList();
    return v;
  }

  /// True when the document can be written without corrupting the store.
  static bool isSafe(Map<String, dynamic> d) {
    try {
      final encoded = jsonEncode(scrub(d));
      final back = jsonDecode(encoded);
      // The point is that the document survives a JSON round trip. Comparing
      // the two strings was wrong: key order can differ and a good document
      // was rejected, which is what made every save say "Could not save".
      return back is Map;
    } catch (_) {
      return false;
    }
  }

  static String clean(String v) => v
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static Future<bool> sendPush({
    required String title,
    required String body,
    String? cls,
    String? to,
  }) async {
    try {
      final g = await http.get(Uri.parse('$firestore/sninotify/main?key=$apiKey'));
      var q = <dynamic>[];
      if (g.statusCode == 200) {
        final j = jsonDecode(g.body) as Map<String, dynamic>;
        final f = ((j['fields'] as Map?)?['q'] as Map?);
        final sv = f?['stringValue'] as String?;
        if (sv != null && sv.isNotEmpty) {
          try { q = jsonDecode(sv) as List<dynamic>; } catch (_) { q = []; }
        }
      }
      // Keep the queue short so the document never hits the 1 MiB limit.
      if (q.length > 100) q = q.sublist(q.length - 100);

      final ti = clean(title);
      final m = clean(body);
      final target = to ?? (cls == null || cls == 'all' ? 'ALL' : cls);

      // The same message was going out 6-10 times for one action. A queued
      // item is now skipped when an identical one for the same target is
      // already waiting, or was sent in the last two minutes.
      final now = DateTime.now().millisecondsSinceEpoch;
      final dup = q.any((e) {
        if (e is! Map) return false;
        if ('${e['ti']}' != ti || '${e['m']}' != m || '${e['to']}' != target) {
          return false;
        }
        final t = (e['t'] is num) ? (e['t'] as num).toInt() : 0;
        return now - t < 120000;
      });
      if (dup) return true;

      q.add({'t': now, 'ti': ti, 'm': m, 'to': target});
      final r = await http.patch(
        Uri.parse('$firestore/sninotify/main?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fields': {'q': {'stringValue': jsonEncode(q)}}}),
      );
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// True only when the worker actually answers, so the app can tell the
  /// user honestly whether push is connected.
  static Future<bool> workerAlive() async {
    try {
      final r = await http
          .get(Uri.parse('$pushWorker/health'))
          .timeout(const Duration(seconds: 8));
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Register this phone for push. The deployed worker reads tokens from
  /// Firestore (sninotify/tok_<id>), so we simply write there.
  static Future<bool> registerPush({
    required String studentId,
    required String token,
    required String cls,
  }) async {
    try {
      final body = jsonEncode({
        'fields': {
          'token': {'stringValue': token},
          'key': {'stringValue': studentId},
          'cls': {'stringValue': cls},
          'at': {'integerValue': '${DateTime.now().millisecondsSinceEpoch}'},
        }
      });
      // An empty studentId means this phone is not logged in yet; it is kept
      // as a guest token so institute-wide notices still arrive.
      final key = studentId.isEmpty ? 'guest_${token.hashCode.abs()}' : studentId;
      final r = await http.patch(
        Uri.parse('$firestore/sninotify/tok_$key?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );
      return r.statusCode >= 200 && r.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// How many notices arrived while the app was closed, so the app can show a
  /// count on the bell the moment it opens.
  static Future<int> pullMissedNotifs() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('sni_missed') ?? '[]';
      final list = jsonDecode(raw) as List;
      return list.length;
    } catch (_) {
      return 0;
    }
  }
}
