import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color _seed = Color(0xFF607D8B);

  /// The app's one typeface, used for all text.
  static const String displayFont = 'Righteous';

  static ThemeData light() => _withDisplayFont(
    ThemeData(
      useMaterial3: true,
      fontFamily: displayFont,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seed,
        brightness: Brightness.light,
      ),
    ),
  );

  static ThemeData dark() => _withDisplayFont(
    ThemeData(
      useMaterial3: true,
      fontFamily: displayFont,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seed,
        brightness: Brightness.dark,
      ),
    ),
  );

  static ThemeData _withDisplayFont(ThemeData t) {
    TextStyle? d(TextStyle? s) =>
        s?.copyWith(fontFamily: displayFont, letterSpacing: 0.4);
    final tt = t.textTheme;
    return t.copyWith(
      // Keep app bars one flat colour: Material 3 otherwise turns them grey
      // whenever content scrolls underneath.
      appBarTheme: t.appBarTheme.copyWith(
        // Material 3 also swaps the bar to a lighter "surfaceContainer"
        // colour when scrolled under, unless a background colour is set.
        backgroundColor: t.colorScheme.surface,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      textTheme: tt.copyWith(
        headlineLarge: d(tt.headlineLarge),
        headlineMedium: d(tt.headlineMedium),
        headlineSmall: d(tt.headlineSmall),
        titleLarge: d(tt.titleLarge),
        titleMedium: d(tt.titleMedium),
        titleSmall: d(tt.titleSmall),
        labelLarge: d(tt.labelLarge),
      ),
    );
  }
}
