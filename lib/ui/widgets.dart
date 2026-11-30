import 'dart:io';

import 'package:flutter/material.dart';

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

Widget accentBar(List<String> hexes, {double height = 4}) => Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: accentColors(hexes)),
        borderRadius: BorderRadius.circular(2),
      ),
    );

Widget boxArtImage(
  String? path, {
  double width = 64,
  double height = 88,
  List<String>? accent,
}) {
  final hasImage = path != null && File(path).existsSync();
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: width,
      height: height,
      child: hasImage
          ? Image.file(File(path), fit: BoxFit.cover)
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
