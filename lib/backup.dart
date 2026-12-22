// Small helpers for the backup JSON file: write it to a folder the phone can
// reach, and hand it to the share sheet so it can be mailed or kept anywhere.

import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class Backup {
  /// Writes the JSON to the app's documents folder and returns the full path,
  /// or null if it could not be written.
  static Future<String?> saveJson(String name, String body) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$name');
      await file.writeAsString(body);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  /// Opens the phone's share sheet so the file can go to WhatsApp, mail or
  /// Drive. Failures are ignored: the file is already on the phone.
  static Future<void> share(String path, String name) async {
    try {
      await Share.shareXFiles([XFile(path)], text: name);
    } catch (_) {}
  }
}
