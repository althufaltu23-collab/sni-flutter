import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api.dart';
import 'services.dart';
import 'outbox.dart';

/// A snapshot of one Firestore document plus its version stamp.
class Snap {
  final Map<String, dynamic> data;
  final String? updateTime;
  Snap(this.data, this.updateTime);
}

/// Safe reads and writes.
///
/// Two rules that stop data loss:
///   1. If a read fails we never write. A blind write would replace the whole
///      document with whatever this phone happens to hold.
///   2. Every write carries the version we read, so if someone else wrote in
///      between, Firestore rejects it and we read again.
class Store {
  /// null means the read FAILED. A Snap with {} means the document is empty.
  static Future<Snap?> read(String doc) async {
    try {
      final r = await http
          .get(Uri.parse('${Api.base}/snisync/$doc?key=${Api.key}'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 404) return Snap(<String, dynamic>{}, null);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final raw = ((j['fields'] as Map?)?['data'] as Map?)?['stringValue'] as String?;
      final d = (raw == null || raw.isEmpty)
          ? <String, dynamic>{}
          : jsonDecode(Api.unseal(raw)) as Map<String, dynamic>;
      return Snap(d, j['updateTime'] as String?);
    } catch (_) {
      return null;
    }
  }

  /// Read, change only what you need, write back. Retries when someone else
  /// wrote in the meantime.
  static Future<bool> update(
      String doc, void Function(Map<String, dynamic>) change) async {
    Map<String, dynamic>? lastSafe;
    for (var i = 0; i < 5; i++) {
      final s = await read(doc);
      if (s == null) {
        // No read at all - keep whatever we already had and stop.
        if (lastSafe != null) {
          await Outbox.add(doc, lastSafe);
          return true;
        }
        return false; // never write blind
      }
      change(s.data);
      // Strip control characters and prove the JSON survives a round trip.
      final safe = Services.scrub(s.data);
      if (safe is! Map<String, dynamic>) return false;
      if (!Services.isSafe(safe)) return false;
      lastSafe = safe;
      final pre = s.updateTime != null
          ? 'currentDocument.updateTime=${Uri.encodeQueryComponent(s.updateTime!)}'
          : 'currentDocument.exists=false';
      try {
        final r = await http.patch(
          Uri.parse('${Api.base}/snisync/$doc?key=${Api.key}&$pre'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'fields': {
              'data': {'stringValue': Api.seal(jsonEncode(safe))}
            }
          }),
        );
        if (r.statusCode >= 200 && r.statusCode < 300) return true;
        if (r.statusCode != 400 && r.statusCode != 409) return false;
      } catch (_) {
        return false;
      }
      await Future.delayed(Duration(milliseconds: 250 * (i + 1)));
    }
    // The server refused (usually the daily write quota). Keep the change
    // locally and let the outbox send it when the quota resets.
    if (lastSafe != null) {
      await Outbox.add(doc, lastSafe);
      return true;
    }
    return false;
  }
}
