import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../repository.dart';
import '../seed_data.dart';
import 'storage_service.dart';

/// Logo packs (premium): a .zip with `pack.json` plus logo images, applied
/// in one go. Each entry names a system by its key (or name) and a logo
/// file inside the zip:
///
/// ```json
/// {"format": "attract-mode-logo-pack", "version": 1,
///  "systems": [{"key": "atari-2600", "logo": "logos/atari-2600.png"}]}
/// ```
class LogoPackService {
  LogoPackService(this.repo, {StorageService? storage})
      : _storage = storage ?? StorageService();

  final AppRepository repo;
  final StorageService _storage;

  static const String manifest = 'pack.json';
  static const String format = 'attract-mode-logo-pack';

  /// True for a logo pack (as opposed to a backup or anything else).
  static bool isLogoPack(List<int> bytes) {
    try {
      final a = ZipDecoder().decodeBytes(bytes);
      return a.findFile(manifest) != null && a.findFile('backup.json') == null;
    } catch (_) {
      return false;
    }
  }

  Future<int> importFrom(String path) =>
      importBytes(File(path).readAsBytesSync());

  /// Applies every logo in the pack whose system exists here. Returns how
  /// many systems got a logo.
  Future<int> importBytes(Uint8List bytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('That file is not a logo pack (.zip).');
    }
    final m = archive.findFile(manifest);
    if (m == null) {
      throw const FormatException('That file is not a logo pack (no pack.json).');
    }
    final data = jsonDecode(utf8.decode(m.content)) as Map<String, Object?>;
    if (data['format'] != format) {
      throw const FormatException('That file is not an Attract Mode logo pack.');
    }
    final systems = await repo.getSystems();
    final keyToName = {
      for (final s in seedSystems) s['key'] as String: s['name'] as String,
    };
    var applied = 0;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (final raw in (data['systems'] as List? ?? const [])) {
      final entry = (raw as Map).cast<String, Object?>();
      final key = entry['key'] as String?;
      final name = entry['name'] as String? ?? keyToName[key];
      final logoName = entry['logo'] as String?;
      if (logoName == null) continue;
      final system = systems
              .where((s) => key != null && s.seedKey == key)
              .firstOrNull ??
          systems.where((s) => s.name == name).firstOrNull;
      if (system == null) continue;
      final file = archive.findFile(logoName);
      if (file == null || !file.isFile) continue;
      final ext = p.extension(logoName).toLowerCase();
      final rel = await _storage.saveImageBytes(
        file.content,
        subdir: 'logos',
        filename: '$stamp-${system.id}${ext.isEmpty ? '.png' : ext}',
      );
      await repo.setSystemLogo(system.id, rel);
      applied++;
    }
    return applied;
  }
}
