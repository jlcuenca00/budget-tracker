import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/theme.dart';
import 'package:money_tracker/app/typography.dart';

void main() {
  for (final dark in [false, true]) {
    test('Manrope role hierarchy is consistent in theme dark=$dark', () {
      final theme = buildTheme(dark: dark);
      final text = theme.textTheme;
      for (final style in [
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
        text.headlineMedium,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(style!.fontFamily, 'Manrope');
      }
      expect(text.displayLarge!.fontVariations!.single.value, 750);
      expect(text.bodyMedium!.fontWeight, FontWeight.w700);
      expect(text.bodySmall!.fontWeight, FontWeight.w600);
      expect(text.labelSmall!.fontWeight, FontWeight.w600);
      expect(text.headlineLarge!.fontWeight, FontWeight.w800);
      expect(AppTypography.amount.fontVariations!.single.value, 750);
      expect(AppTypography.keypad.fontWeight, FontWeight.w600);
      expect(AppTypography.keypad.fontSize, 46);
      expect(AppTypography.pillLabel.fontWeight, FontWeight.w700);
      expect(AppTypography.pillValue.fontWeight, FontWeight.w800);
      expect(AppTypography.pillValue.fontVariations!.single.value, 800);
      expect(AppTypography.pillInkStroke, .4);
      expect(
        theme.filledButtonTheme.style!.textStyle!.resolve({})!.fontFamily,
        'Manrope',
      );
    });
  }
}
