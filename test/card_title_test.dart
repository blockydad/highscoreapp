import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/ui/system_carousel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('Righteous')..addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/Righteous-Regular.ttf').readAsBytesSync(),
            ),
          ),
        ))
        .load();
  });

  test('two-line split prefers the slash, else the most central space', () {
    expect(
      SystemCardTitle.twoLines('Magnavox Odyssey 2 / Philips Videopac'),
      'Magnavox Odyssey 2 /\nPhilips Videopac',
    );
    expect(
      SystemCardTitle.twoLines('Atari 8-bit Computers'),
      'Atari 8-bit\nComputers',
    );
    expect(SystemCardTitle.twoLines('Arcade'), 'Arcade');
  });

  Future<String> rendered(WidgetTester tester, String name) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: SizedBox(width: 216, child: SystemCardTitle(name))),
      ),
    );
    return tester.widget<Text>(find.byType(Text)).data!;
  }

  testWidgets('short names stay on one line; long ones wrap', (tester) async {
    expect(await rendered(tester, 'Arcade'), 'ARCADE');
    expect(
      await rendered(tester, 'Magnavox Odyssey 2 / Philips Videopac'),
      'MAGNAVOX ODYSSEY 2 /\nPHILIPS VIDEOPAC',
    );
    expect(tester.takeException(), isNull); // no overflow
  });
}
