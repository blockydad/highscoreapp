import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/ui/credits_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('credits list photos, fonts and the trademark notice',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CreditsScreen()));
    expect(find.text('Credits'), findsOneWidget);
    // The list builds lazily, so scroll each entry into view before checking.
    for (final text in [
      'Amiga 600 photo',
      'Atari 1040STf photo',
      'Intellivision photo',
      'ZX Spectrum photo',
      'Righteous font',
      'EightBit Atari font',
      trademarkNotice,
    ]) {
      await tester.scrollUntilVisible(find.text(text), 200);
      expect(find.text(text), findsOneWidget);
    }
  });

  test('every CC BY-SA photo credit names Wikimedia Commons and the edits', () {
    for (final c in photoCredits) {
      expect(c.note, contains('Wikimedia Commons'), reason: c.subject);
      expect(c.note, contains('cropped'), reason: c.subject);
    }
  });
}
