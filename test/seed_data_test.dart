import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/models.dart';
import 'package:highscoreapp/seed_data.dart';

void main() {
  test('seed data has unique systems and keys with valid colors and screenscraper ids', () {
    expect(seedSystems.length, 27);
    final keys = seedSystems.map((s) => s['key'] as String).toList();
    expect(keys.toSet().length, keys.length);
    final names = seedSystems.map((s) => s['name'] as String).toList();
    expect(names.toSet().length, names.length);
    for (final s in seedSystems) {
      final colors = (s['accentColors'] as List).cast<String>();
      expect(colors, isNotEmpty);
      for (final c in colors) {
        expect(RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(c), isTrue);
      }
      expect(s['screenscraperId'] as String, isNotEmpty);
      expect(s['imageAsset'] as String, startsWith('assets/system_images/'));
    }
  });

  test('RetroSystem.fromMap parses accent colors and screenscraper id', () {
    final sys = RetroSystem.fromMap({
      'id': 1,
      'name': 'Vectrex',
      'accent_colors': jsonEncode(['#00E5FF', '#40E0D0']),
      'screenscraper_id': '102',
    });
    expect(sys.accentColors, ['#00E5FF', '#40E0D0']);
    expect(sys.screenscraperId, '102');
  });
}
