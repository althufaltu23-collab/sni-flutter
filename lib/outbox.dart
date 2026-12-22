// When the server refuses a write - most often because the Firestore free
// tier daily write quota is finished - the change is kept here instead of
// being thrown away. It is retried on its own, without asking the user, and
// goes up as soon as the quota resets.
//
// A queued item is the whole document as it should look, so replaying it is
// idempotent: sending the same item twice cannot corrupt anything.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Outbox {
  static const _k = 'sni_outbox';

  /// How many documents can wait at once. Each entry is a whole document, so
  /// this stays small on purpose.
  static const _max = 60;

  static Future<List<Map<String, dynamic>>> _all() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_k);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _put(List<Map<String, dynamic>> items) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_k, jsonEncode(items));
  }

  /// Keeps the newest copy of a document. Queuing the same document twice
  /// replaces the older entry rather than adding a second one.
  static Future<void> add(String doc, Map<String, dynamic> data) async {
    final items = await _all();
    items.removeWhere((e) => '${e['doc']}' == doc);
    items.add({
      'doc': doc,
      'data': data,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    while (items.length > _max) {
      items.removeAt(0);
    }
    await _put(items);
  }

  static Future<int> count() async => (await _all()).length;

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_k);
  }

  /// Tries every queued document once, oldest first. Returns how many went up.
  /// `send` is the real network write, passed in so this file stays free of
  /// any HTTP or Firebase details.
  static Future<int> flush(
      Future<bool> Function(String doc, Map<String, dynamic> data) send) async {
    final items = await _all();
    if (items.isEmpty) return 0;

    final left = <Map<String, dynamic>>[];
    var sent = 0;
    for (final item in items) {
      final doc = '${item['doc'] ?? ''}';
      final data = item['data'];
      if (doc.isEmpty || data is! Map) continue;
      var ok = false;
      try {
        ok = await send(doc, Map<String, dynamic>.from(data));
      } catch (_) {
        ok = false;
      }
      if (ok) {
        sent++;
      } else {
        // Stop at the first refusal: if the quota is still gone, the rest will
        // fail too, and retrying them all just wastes time.
        left.add(item);
      }
    }
    // Anything not yet tried stays in the queue.
    final tried = items.length - left.length;
    if (tried < items.length) {
      left.addAll(items.skip(tried + left.length));
    }
    await _put(left);
    return sent;
  }
}
