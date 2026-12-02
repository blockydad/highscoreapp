import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import 'media_paths.dart';

class StorageService {
  /// Saves image bytes under the app's private documents directory and
  /// returns the path *relative* to it (what the database stores).
  Future<String> saveImageBytes(
    Uint8List bytes, {
    required String subdir,
    required String filename,
  }) async {
    final rel = p.posix.join(subdir, filename);
    final file = File(p.join(MediaPaths.base, subdir, filename));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    return rel;
  }

  Future<String> savePickedImage(XFile xfile, {required String subdir}) async {
    final bytes = await xfile.readAsBytes();
    return saveImageBytes(
      bytes,
      subdir: subdir,
      filename: '${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
  }
}
