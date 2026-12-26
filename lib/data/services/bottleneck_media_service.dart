import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Persists picked or shared bottleneck photos inside the app's private
/// documents directory so Android cache pruning never deletes them.
class BottleneckMediaService {
  static const _uuid = Uuid();

  static Future<Directory> _photosDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bottleneck_photos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Opens the native Android Photo Picker to choose one or more images,
  /// copies them into persistent local storage, and returns the saved file paths.
  static Future<List<String>> pickAndPersistPhotos() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) return const [];

      final saved = <String>[];
      for (final file in result.files) {
        final srcPath = file.path;
        if (srcPath == null || srcPath.isEmpty) continue;
        final copied = await persistPhotoFromPath(srcPath);
        if (copied != null) saved.add(copied);
      }
      return saved;
    } catch (_) {
      return const [];
    }
  }

  static Future<String?> persistPhotoFromPath(String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) return null;
      final dir = await _photosDir();
      final ext = p.extension(sourcePath).toLowerCase();
      final safeExt =
          ext.isNotEmpty && ext.length <= 6 ? ext : '.jpg';
      final destPath = p.join(dir.path, '${_uuid.v4()}$safeExt');
      await src.copy(destPath);
      return destPath;
    } catch (_) {
      return null;
    }
  }
}
