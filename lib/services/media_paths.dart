import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Box art and screenshots live under the app's documents directory. The
/// database stores their paths *relative* to it (e.g. `boxart/123.jpg`),
/// because iOS moves the app container on updates and absolute paths break.
class MediaPaths {
  MediaPaths._();

  static const List<String> mediaDirs = ['boxart', 'screenshots', 'logos'];

  static String? _base;

  static String get base {
    final b = _base;
    if (b == null) {
      throw StateError('MediaPaths.init() has not been called');
    }
    return b;
  }

  static Future<void> init() async {
    _base ??= (await getApplicationDocumentsDirectory()).path;
  }

  /// For tests.
  static void setBaseForTesting(String? base) => _base = base;

  /// Converts any stored path (relative, or a legacy absolute path from an
  /// older install or another device) to the relative form. Returns null
  /// when the path is not inside one of the media directories.
  static String? toRelative(String? stored) {
    if (stored == null || stored.isEmpty) return null;
    final parts = p.posix.split(stored.replaceAll('\\', '/'));
    for (var i = parts.length - 2; i >= 0; i--) {
      if (mediaDirs.contains(parts[i])) {
        return p.posix.joinAll(parts.sublist(i));
      }
    }
    return null;
  }

  /// Absolute path on this device for a stored path, or null.
  static String? resolve(String? stored) {
    final rel = toRelative(stored);
    if (rel == null) return null;
    return p.join(base, rel);
  }

  /// The image file for a stored path if it exists on this device.
  static File? existingFile(String? stored) {
    final abs = resolve(stored);
    if (abs == null) return null;
    final f = File(abs);
    return f.existsSync() ? f : null;
  }
}
