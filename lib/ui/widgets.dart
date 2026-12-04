import 'package:material_ui/material_ui.dart';

import '../services/media_paths.dart';

List<Color> accentColors(List<String> hexes) => hexes
    .map((h) => Color(int.parse(h.replaceFirst('#', ''), radix: 16) | 0xFF000000))
    .toList();

Decoration accentDecoration(List<String> hexes) {
  final colors = accentColors(hexes);
  if (colors.length == 1) {
    return BoxDecoration(
      color: colors.first,
      borderRadius: BorderRadius.circular(12),
    );
  }
  return BoxDecoration(
    gradient: LinearGradient(colors: colors),
    borderRadius: BorderRadius.circular(12),
  );
}

Widget accentBar(List<String> hexes, {double height = 4}) {
  final colors = accentColors(hexes);
  // A gradient needs at least two colors; single-color systems get a solid bar.
  return Container(
    height: height,
    decoration: BoxDecoration(
      color: colors.length == 1 ? colors.first : null,
      gradient: colors.length > 1 ? LinearGradient(colors: colors) : null,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

Widget systemImage(
  String? asset, {
  double size = 40,
  List<String>? accent,
}) {
  final BoxDecoration fallbackDecoration = accent == null
      ? BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(8),
        )
      : BoxDecoration(
          gradient: accentColors(accent).length > 1
              ? LinearGradient(colors: accentColors(accent))
              : null,
          color: accentColors(accent).length == 1
              ? accentColors(accent).first
              : null,
          borderRadius: BorderRadius.circular(8),
        );
  final Widget fallback = Container(
    width: size,
    height: size,
    decoration: fallbackDecoration,
    child: Icon(Icons.devices, color: Colors.white54, size: size * 0.5),
  );
  if (asset == null) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: fallback,
    );
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    ),
  );
}

Widget boxArtImage(
  String? path, {
  double width = 64,
  double height = 88,
  List<String>? accent,
}) {
  final file = MediaPaths.existingFile(path);
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: width,
      height: height,
      child: file != null
          ? Image.file(file, fit: BoxFit.cover)
          : Container(
              decoration: accent != null
                  ? accentDecoration(accent)
                  : BoxDecoration(
                      color: Colors.grey.shade800,
                      borderRadius: BorderRadius.circular(12),
                    ),
              child: const Icon(
                Icons.videogame_asset,
                color: Colors.white54,
              ),
            ),
    ),
  );
}
