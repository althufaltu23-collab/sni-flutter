import 'package:url_launcher/url_launcher.dart';

/// Opens a photo, video, PDF or any file link in the phone's own viewer.
class Opener {
  static Future<bool> open(String url) async {
    if (url.isEmpty) return false;
    try {
      final u = Uri.parse(url);
      if (!await launchUrl(u, mode: LaunchMode.externalApplication)) {
        return await launchUrl(u, mode: LaunchMode.platformDefault);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
