import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class StorageService {
  Future<Directory> _subdir(String name) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, name));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> saveImageBytes(
    Uint8List bytes, {
    required String subdir,
    required String filename,
  }) async {
    final dir = await _subdir(subdir);
    final file = File(p.join(dir.path, filename));
    await file.writeAsBytes(bytes);
    return file.path;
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
