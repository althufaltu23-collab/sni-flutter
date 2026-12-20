import 'dart:io';
import 'package:video_compress/video_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'services.dart';

/// Photo, video and any file. Everything goes to Cloudinary and the returned
/// link is what gets saved, so large videos work too.
class Upload {
  static final _picker = ImagePicker();

  /// Allowed extensions and the largest file we will send. Cloudinary's free
  /// tier stops at 100 MB, and rejecting a wrong type here is what keeps a
  /// stray .exe or a 2 GB video out of the institute's media library.
  static const _allowed = {
    'jpg','jpeg','png','gif','webp','heic','pdf','doc','docx','xls','xlsx',
    'ppt','pptx','txt','csv','mp4','mov','m4a','mp3','zip',
  };
  // No local ceiling: let the storage service decide, not the app.
  static const _maxMb = 100000;

  static String? _check(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : '';
    if (ext.isEmpty || !_allowed.contains(ext)) {
      return 'That file type is not allowed ($ext)';
    }
    try {
      final mb = File(path).lengthSync() / (1024 * 1024);
      if (mb > _maxMb) return 'That file is too large (${mb.round()} MB)';
    } catch (_) {}
    return null;
  }

  static Future<String?> photo({bool camera = false}) async {
    try {
      // Compress before upload: cap the long edge and drop the quality, so a
      // 8 MB phone photo arrives as a few hundred KB and still looks sharp.
      final x = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 62,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (x == null) return null;
      final bad = _check(x.path);
      if (bad != null) return null;
      return await Services.upload(x.path);
    } catch (_) {
      return null;
    }
  }

  /// Shrinks a video before it leaves the phone. The phone's own encoder does
  /// the work, so no FFmpeg binary has to be bundled and the APK stays small.
  static Future<String?> compressVideo(String path) async {
    try {
      final info = await VideoCompress.compressVideo(
        path,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );
      final out = info?.file?.path;
      return (out != null && out.isNotEmpty) ? out : path;
    } catch (_) {
      return path; // never block the upload just because compression failed
    }
  }

  static Future<String?> video({bool camera = false}) async {
    try {
      final x = await _picker.pickVideo(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(minutes: 10),
      );
      if (x == null) return null;
      final bad = _check(x.path);
      if (bad != null) return null;
      // Shrink first, then upload the smaller file.
      final small = await compressVideo(x.path);
      return await Services.upload(small ?? x.path);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> anyFile() async {
    try {
      final r = await FilePicker.platform.pickFiles();
      final p = r?.files.single.path;
      if (p == null) return null;
      final bad = _check(p);
      if (bad != null) return null;
      return await Services.upload(p);
    } catch (_) {
      return null;
    }
  }

  /// Pick and upload several files in one go, so the office does not have to
  /// attach them one at a time. Returns the URLs that went up successfully.
  static Future<List<String>> anyFiles() async {
    final out = <String>[];
    try {
      final r = await FilePicker.platform.pickFiles(allowMultiple: true);
      if (r == null) return out;
      for (final f in r.files) {
        final p = f.path;
        if (p == null) continue;
        if (_check(p) != null) continue;
        final u = await Services.upload(p);
        if (u != null && u.isNotEmpty) out.add(u);
      }
    } catch (_) {}
    return out;
  }
}
