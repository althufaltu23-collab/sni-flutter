import 'services.dart';

/// One place that decides who gets a push after an admin change.
/// Every admin screen calls this instead of nothing.
class Notify {
  /// Everyone in one class, or every student when cls is null or 'all'.
  static Future<void> cls(String? cls, String title, String body) =>
      Services.sendPush(title: title, body: body, cls: cls);

  /// One student only.
  static Future<void> student(String id, String title, String body) =>
      // Tokens are registered under STU:<id>, so the send must use the same
      // key or the worker finds no device for that child.
      Services.sendPush(
          title: title, body: body, to: id.startsWith('STU:') ? id : 'STU:$id');
}
