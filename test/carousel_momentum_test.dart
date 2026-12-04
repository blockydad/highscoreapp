import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/models.dart';
import 'package:highscoreapp/ui/system_carousel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final systems = [
    for (var i = 0; i < 15; i++)
      SystemSummary(
        system: RetroSystem(
          id: i,
          name: 'System $i',
          accentColors: const ['#FF0000'],
          screenscraperId: '$i',
        ),
        gameCount: 1,
      ),
  ];

  Future<PageController> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SystemCarousel(systems: systems, onOpen: (_) {})),
    ));
    final view = tester.widget<PageView>(find.byType(PageView));
    return view.controller!;
  }

  testWidgets('a gentle swipe moves exactly one card', (tester) async {
    final c = await pump(tester);
    await tester.fling(find.byType(PageView), const Offset(-150, 0), 400);
    await tester.pumpAndSettle();
    expect(c.page, closeTo(1, 0.01));
  });

  testWidgets('a hard fling rolls through several cards and lands on one',
      (tester) async {
    final c = await pump(tester);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 6000);
    await tester.pumpAndSettle();
    final page = c.page!;
    expect(page, greaterThanOrEqualTo(4));
    expect(page, closeTo(page.roundToDouble(), 0.01));
  });

  testWidgets('a fling never runs past the last card', (tester) async {
    final c = await pump(tester);
    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 20000);
      await tester.pumpAndSettle();
    }
    expect(c.page, closeTo(14, 0.01));
  });
}
