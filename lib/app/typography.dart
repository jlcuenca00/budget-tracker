import 'package:material_ui/material_ui.dart';

/// Outfit throughout, with Manrope only for unsupported currency glyphs.
abstract final class AppTypography {
  static const family = 'Outfit';
  static const displayFamily = 'Outfit';
  static const amount = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: ['Manrope'],
    fontSize: 80,
    height: 1,
    letterSpacing: -1,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation.weight(750)],
  );
  static const keypad = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: ['Manrope'],
    fontSize: 46,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation.weight(700)],
  );
  static const pillLabel = TextStyle(
    fontFamily: family,
    fontFamilyFallback: ['Manrope'],
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  static const pillValue = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: ['Manrope'],
    fontSize: 28,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation.weight(800)],
  );
  // Keep the existing subtle emphasis until the new face is reviewed on device.
  static const pillInkStroke = .4;

  static TextStyle _role(double size, FontWeight weight) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: ['Manrope'],
    fontSize: size,
    fontWeight: weight,
    letterSpacing: 0,
  );

  static TextTheme theme(Color color) => TextTheme(
    displayLarge: _role(
      57,
      FontWeight.w700,
    ).copyWith(fontVariations: const [FontVariation.weight(750)]),
    displayMedium: _role(45, FontWeight.w800),
    displaySmall: _role(22, FontWeight.w600),
    headlineLarge: _role(36, FontWeight.w700),
    headlineMedium: _role(28, FontWeight.w600),
    headlineSmall: _role(24, FontWeight.w600),
    titleLarge: _role(22, FontWeight.w600),
    titleMedium: _role(16, FontWeight.w600),
    titleSmall: _role(14, FontWeight.w600),
    bodyLarge: _role(16, FontWeight.w500),
    bodyMedium: _role(14, FontWeight.w500),
    bodySmall: _role(14, FontWeight.w400),
    labelLarge: _role(14, FontWeight.w600),
    labelMedium: _role(12, FontWeight.w600),
    labelSmall: _role(11, FontWeight.w500),
  ).apply(bodyColor: color, displayColor: color);
}
