import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The top bar must not change colour when content scrolls under it
/// (Josh saw the game screen's bar turn grey).
void main() {
  for (final (name, theme) in [
    ('dark', AppTheme.dark()),
    ('light', AppTheme.light()),
  ]) {
    testWidgets('$name app bar keeps its colour when scrolled under', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: AppBar(title: const Text('Airlock')),
            body: ListView(
              children: [for (var i = 0; i < 60; i++) Text('row $i')],
            ),
          ),
        ),
      );
      Color barColor() => tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;
      final before = barColor();
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(barColor(), before);
    });
  }
}
