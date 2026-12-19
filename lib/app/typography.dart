import 'package:material_ui/material_ui.dart';

/// Manrope roles verified against Buckwheat's Typography.kt and component use.
abstract final class AppTypography {
  static const family = 'Manrope';
  static const amount = TextStyle(
    fontFamily: family,
    fontSize: 80,
    height: 1,
    letterSpacing: -1,
    fontWeight: FontWeight.w700,
    // The source uses 750, between Flutter's named 700/800 weights.
    fontVariations: [FontVariation.weight(750)],
  );
  static const keypad = TextStyle(
    fontFamily: family,
    fontSize: 46,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation.weight(700)],
  );
  static const pillLabel = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static const pillValue = TextStyle(
    fontFamily: family,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation.weight(800)],
  );
  // Manrope ends at 800; a thin matching outline adds real visual weight.
  static const pillInkStroke = .4;

  static TextStyle _role(double size, FontWeight weight) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: weight,
    letterSpacing: 0,
  );

  static TextTheme theme(Color color) => TextTheme(
    displayLarge: _role(
      57,
      FontWeight.w700,
    ).copyWith(fontVariations: const [FontVariation.weight(750)]),
    // Buckwheat requests 900 here, but its font's weight axis ends at 800.
    displayMedium: _role(45, FontWeight.w800),
    displaySmall: _role(22, FontWeight.w600),
    headlineLarge: _role(36, FontWeight.w800),
    headlineMedium: _role(28, FontWeight.w700),
    headlineSmall: _role(24, FontWeight.w700),
    titleLarge: _role(22, FontWeight.w700),
    titleMedium: _role(16, FontWeight.w700),
    titleSmall: _role(14, FontWeight.w700),
    bodyLarge: _role(16, FontWeight.w700),
    bodyMedium: _role(14, FontWeight.w700),
    bodySmall: _role(14, FontWeight.w600),
    labelLarge: _role(14, FontWeight.w700),
    labelMedium: _role(12, FontWeight.w700),
    labelSmall: _role(11, FontWeight.w600),
  ).apply(bodyColor: color, displayColor: color);
}
