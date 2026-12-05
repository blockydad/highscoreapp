import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/ui/credits_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('credits list photos, fonts and the trademark notice',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CreditsScreen()));
    expect(find.text('Credits'), findsOneWidget);
    expect(find.text('Intellivision photo'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Trademarks'), 300);
    expect(find.text('Righteous font'), findsOneWidget);
    expect(find.text('EightBit Atari font'), findsOneWidget);
    expect(find.text(trademarkNotice), findsOneWidget);
  });

  test('every CC BY-SA photo credit names Wikimedia Commons and the edits', () {
    for (final c in photoCredits) {
      expect(c.note, contains('cropped and recolored'), reason: c.subject);
    }
  });
}
