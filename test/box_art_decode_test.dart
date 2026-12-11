import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

// A 1x1 transparent PNG.
const _png = [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('boxart');
    Directory('${tmp.path}/boxart').createSync();
    File('${tmp.path}/boxart/a.png').writeAsBytesSync(_png);
    MediaPaths.setBaseForTesting(tmp.path);
  });
  tearDown(() {
    MediaPaths.setBaseForTesting(null);
    tmp.deleteSync(recursive: true);
  });

  // Regression: grid tiles pass an infinite size; decoding must use the
  // tile's real size instead of throwing (which showed a gray box).
  testWidgets('box art in a grid tile with infinite size still shows', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 110,
            height: 150,
            child: boxArtImage(
              'boxart/a.png',
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image as ResizeImage;
    expect(provider.height, (150 * tester.view.devicePixelRatio).ceil());
  });

  testWidgets('fixed-size box art decodes at its drawn height', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: boxArtImage('boxart/a.png', width: 96, height: 132),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as ResizeImage).height,
      (132 * tester.view.devicePixelRatio).ceil(),
    );
  });
}
