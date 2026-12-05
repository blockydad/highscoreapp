import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/ui/logo.dart';
import 'package:highscoreapp/ui/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Righteous')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/Righteous-Regular.ttf').readAsBytesSync(),
          ),
        ),
      );
    await loader.load();
  });

  testWidgets('splash shows the logo on black, then fades to the next screen',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          next: (_) => const Scaffold(body: Text('HOME')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AttractModeLogo), findsOneWidget);
    expect(find.bySemanticsLabel('Attract Mode'), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Colors.black);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image == const AssetImage('assets/images/burl.jpg'),
      ),
      findsOneWidget,
    );
    expect(find.text('HOME'), findsNothing);

    final out = Platform.environment['SPLASH_PNG'];
    if (out != null) {
      await expectLater(find.byType(Scaffold), matchesGoldenFile(out));
    }

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(AttractModeLogo), findsNothing);
  });
}
