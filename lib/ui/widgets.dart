import 'package:material_ui/material_ui.dart';

import '../services/media_paths.dart';

/// Device pixels for [logical] pixels, for decoding an image at the size it
/// is drawn instead of its full resolution (a phone photo used as box art
/// can be 12 MP; decoded at 88 px tall it is a few KB).
/// Null when the size isn't known (an unbounded or infinite slot), so the
/// image decodes at full size rather than failing.
int? decodePx(BuildContext context, double logical) {
  if (!logical.isFinite || logical <= 0) return null;
  return (logical * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 4096);
}

List<Color> accentColors(List<String> hexes) => hexes
    .map((h) => Color(int.parse(h.replaceFirst('#', ''), radix: 16) | 0xFF000000))
    .toList();

/// Fills a box with a system's accent colors: one solid color, or equal
/// solid blocks side by side (hard-stop gradient) for multi-color systems.
BoxDecoration accentFill(List<Color> colors, {BorderRadius? borderRadius}) {
  if (colors.length <= 1) {
    return BoxDecoration(
      color: colors.isEmpty ? Colors.grey.shade800 : colors.first,
      borderRadius: borderRadius,
    );
  }
  final n = colors.length;
  return BoxDecoration(
    gradient: LinearGradient(
      colors: [for (final c in colors) ...[c, c]],
      stops: [for (var i = 0; i < n; i++) ...[i / n, (i + 1) / n]],
    ),
    borderRadius: borderRadius,
  );
}

Decoration accentDecoration(List<String> hexes) =>
    accentFill(accentColors(hexes), borderRadius: BorderRadius.circular(12));

Widget accentBar(List<String> hexes, {double height = 4}) => Container(
      height: height,
      decoration: accentFill(accentColors(hexes)),
    );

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
      : accentFill(
          accentColors(accent),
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
    child: Builder(
      builder: (context) => Image.asset(
        asset,
        width: size,
        height: size,
        // Logos are wider than tall, so the width bounds the decode.
        cacheWidth: decodePx(context, size),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => fallback,
      ),
    ),
  );
}

/// Box art (or an accent placeholder) in a [width] x [height] slot. The art is
/// shown whole, scaled to fit and placed by [alignment], with its own corners
/// rounded, so nothing is cropped whatever its proportions.
Widget boxArtImage(
  String? path, {
  double width = 64,
  double height = 88,
  List<String>? accent,
  Alignment alignment = Alignment.bottomCenter,
}) {
  final file = MediaPaths.existingFile(path);
  if (file != null) {
    return SizedBox(
      width: width,
      height: height,
      child: Align(
        alignment: alignment,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LayoutBuilder(
            // Grid tiles pass an infinite height and take their size from
            // the layout, so measure the slot actually given.
            builder: (context, constraints) => Image.file(
              file,
              fit: BoxFit.contain,
              // Box art is taller than wide, so the height bounds it.
              cacheHeight: decodePx(
                context,
                height.isFinite ? height : constraints.maxHeight,
              ),
            ),
          ),
        ),
      ),
    );
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: width,
      height: height,
      child: Container(
        decoration: accent != null
            ? accentDecoration(accent)
            : BoxDecoration(
                color: Colors.grey.shade800,
                borderRadius: BorderRadius.circular(12),
              ),
        child: const Icon(Icons.videogame_asset, color: Colors.white54),
      ),
    ),
  );
}
