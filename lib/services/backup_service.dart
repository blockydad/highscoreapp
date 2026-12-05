import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../repository.dart';
import 'media_paths.dart';

/// Backups are a .zip holding `backup.json` plus every referenced image, so a
/// restore on a new phone brings the box art and screenshots back too.
/// Older plain-JSON backups can still be imported (without images).
class BackupService {
  BackupService(this.repo);

  final AppRepository repo;

  static const String dataEntry = 'backup.json';

  Future<File> exportTo(String zipPath) async {
    final out = File(zipPath);
    await out.writeAsBytes(await buildZip());
    return out;
  }

  /// The backup .zip (data plus images) as bytes.
  Future<Uint8List> buildZip() async {
    final data = await repo.exportBackup();
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes(dataEntry, utf8.encode(jsonEncode(data))),
      );
    for (final rel in await repo.mediaPaths()) {
      final file = MediaPaths.existingFile(rel);
      if (file == null) continue;
      archive.addFile(ArchiveFile.bytes(rel, await file.readAsBytes()));
    }
    return ZipEncoder().encodeBytes(archive);
  }

  /// Imports a .zip backup, or a legacy .json one. Returns the number of
  /// images restored.
  Future<int> importFrom(String path) async =>
      importBytes(await File(path).readAsBytes());

  /// Imports backup bytes (.zip, or legacy .json). Returns the number of
  /// images restored.
  Future<int> importBytes(List<int> bytes) async {
    if (!_isZip(bytes)) {
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      await repo.importBackup(data);
      return 0;
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final dataFile = archive.findFile(dataEntry);
    if (dataFile == null) {
      throw const FormatException('Not an Attract Mode backup (no backup.json)');
    }
    final data =
        jsonDecode(utf8.decode(dataFile.content)) as Map<String, Object?>;
    var restored = 0;
    for (final entry in archive.files) {
      if (!entry.isFile || entry.name == dataEntry) continue;
      final rel = _safeMediaPath(entry.name);
      if (rel == null) continue;
      final out = File(p.join(MediaPaths.base, rel));
      await out.parent.create(recursive: true);
      await out.writeAsBytes(entry.content);
      restored++;
    }
    await repo.importBackup(data);
    return restored;
  }

  static bool _isZip(List<int> bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;

  /// Only accept `boxart/<file>`, `screenshots/<file>` or `logos/<file>`; rejects anything
  /// that could write outside the media folders.
  static String? _safeMediaPath(String name) {
    final parts = p.posix.split(p.posix.normalize(name.replaceAll('\\', '/')));
    if (parts.length != 2) return null;
    if (!MediaPaths.mediaDirs.contains(parts[0])) return null;
    if (parts[1] == '..' || parts[1] == '.' || parts[1].isEmpty) return null;
    return p.posix.joinAll(parts);
  }
}
