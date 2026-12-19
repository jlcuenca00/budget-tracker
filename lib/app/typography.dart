import 'package:material_ui/material_ui.dart';

/// Outfit emphasizes money; DM Sans keeps supporting UI and currency readable.
abstract final class AppTypography {
  static const family = 'DM Sans';
  static const displayFamily = 'Outfit';
  static const amount = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: [family, 'Manrope'],
    fontSize: 80,
    height: 1,
    letterSpacing: -1,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation.weight(750)],
  );
  static const keypad = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: [family, 'Manrope'],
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
    fontFamilyFallback: [family, 'Manrope'],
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
