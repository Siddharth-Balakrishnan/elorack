import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FileSaveResult {
  final bool cancelled;
  final String? location;
  final String fileName;

  const FileSaveResult({
    required this.cancelled,
    this.location,
    required this.fileName,
  });
}

/// Platform-aware helper for saving JSON/CSV exports to user-accessible storage
/// via Android SAF (`Intent.ACTION_CREATE_DOCUMENT`) or desktop `~/Downloads`.
class FileExportHelper {
  FileExportHelper._();

  static const _channel = MethodChannel('app.elorack/files');

  /// Saves [content] under [fileName]. Returns `cancelled: true` if user dismisses
  /// the system save dialog; throws descriptive exceptions on I/O failures.
  static Future<FileSaveResult> saveTextFile({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    if (!kIsWeb && Platform.isAndroid) {
      final uri = await _channel.invokeMethod<String>('saveFile', {
        'fileName': fileName,
        'mimeType': mimeType,
        'content': content,
      });
      if (uri == null || uri.isEmpty) {
        return FileSaveResult(cancelled: true, fileName: fileName);
      }
      return FileSaveResult(
        cancelled: false,
        location: uri,
        fileName: fileName,
      );
    }

    // Desktop fallback (Linux / macOS / Windows): write collision-safe copy to ~/Downloads
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home == null || home.isEmpty) {
      throw const FileSystemException('Could not determine user Downloads folder.');
    }
    final dir = Directory('$home/Downloads');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final target = _uniqueFile(dir, fileName);
    await target.writeAsString(content, flush: true);
    return FileSaveResult(
      cancelled: false,
      location: target.path,
      fileName: target.uri.pathSegments.last,
    );
  }

  /// Opens a user-selected JSON backup file on Android SAF (returns null if cancelled
  /// or unsupported on current platform).
  static Future<String?> pickJsonFile() async {
    if (!kIsWeb && Platform.isAndroid) {
      return _channel.invokeMethod<String>('openJsonFile');
    }
    return null;
  }

  /// Opens the native Android document/file browser (`ACTION_OPEN_DOCUMENT`)
  /// for selecting an image file without broad storage permissions.
  static Future<String?> pickImagePath() async {
    if (!kIsWeb && Platform.isAndroid) {
      return _channel.invokeMethod<String>('pickImageFile');
    }
    return null;
  }

  /// Opens the native Android Photo Gallery / Photo Picker (`ACTION_PICK_IMAGES`
  /// on API 33+, `ACTION_PICK` fallback below) distinct from the Files browser.
  static Future<String?> pickPhotoFromGalleryPath() async {
    if (!kIsWeb && Platform.isAndroid) {
      return _channel.invokeMethod<String>('pickPhotoFromGallery');
    }
    return null;
  }

  static File _uniqueFile(Directory dir, String fileName) {
    final dot = fileName.lastIndexOf('.');
    final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot) : '';
    var candidate = File('${dir.path}/$fileName');
    var idx = 2;
    while (candidate.existsSync()) {
      candidate = File('${dir.path}/${stem}_$idx$ext');
      idx++;
    }
    return candidate;
  }
}
