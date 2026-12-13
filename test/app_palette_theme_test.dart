import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/theme.dart';
import 'package:money_tracker/core/app_palette.dart';

void main() {
  for (final dark in [false, true]) {
    test(
      'Settings selection is brand-colored in ${dark ? 'dark' : 'light'} theme',
      () {
        final theme = buildTheme(dark: dark);
        final p = dark ? AppPalette.dark : AppPalette.light;
        final colors = theme.colorScheme;
        expect(colors.surface, Color(p.panel));
        expect(colors.primary, Color(p.brand));
        expect(colors.secondaryContainer, Color(p.brandTint));
        expect(theme.chipTheme.selectedColor, colors.secondaryContainer);
        expect(colors.secondaryContainer, isNot(Color(p.incomeTint)));
        expect(colors.primary, isNot(Color(p.income)));
        expect(colors.surfaceContainerLow, isNot(colors.surface));
        expect(
          colors.onSurface.computeLuminance() >
              colors.surface.computeLuminance(),
          dark,
        );
      },
    );
  }
}
