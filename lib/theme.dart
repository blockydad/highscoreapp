import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color _seed = Color(0xFF607D8B);

  /// Display face for headings, names, scores and buttons; body text stays in
  /// the platform font for readability.
  static const String displayFont = 'Righteous';

  static ThemeData light() => _withDisplayFont(
        ThemeData(
          useMaterial3: true,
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
