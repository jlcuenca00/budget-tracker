import 'package:material_ui/material_ui.dart';

import '../core/app_palette.dart';
import 'motion.dart';
import 'typography.dart';

/// Shared surfaces stay neutral; only financial actions use semantic accents.
ColorScheme appColorScheme({bool dark = false}) {
  final p = dark ? AppPalette.dark : AppPalette.light;
  return ColorScheme.fromSeed(
    seedColor: Color(p.brand),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: Color(p.brand),
    onPrimary: Color(p.onBrand),
    primaryContainer: Color(p.brandTint),
    onPrimaryContainer: Color(p.onBrandTint),
    secondary: Color(p.brand),
    onSecondary: Color(p.onBrand),
    secondaryContainer: Color(p.brandTint),
    onSecondaryContainer: Color(p.onBrandTint),
    tertiary: Color(p.transfer),
    onTertiary: dark ? const Color(0xFF211F28) : Colors.white,
    tertiaryContainer: Color(p.transferTint),
    onTertiaryContainer: Color(p.ink),
    error: Color(p.expense),
    onError: dark ? const Color(0xFF3B1515) : Colors.white,
    errorContainer: Color(p.expenseTint),
    onErrorContainer: Color(p.ink),
    surface: Color(p.panel),
    onSurface: Color(p.ink),
    onSurfaceVariant: Color(p.muted),
    surfaceContainerLowest: Color(p.canvas),
    surfaceContainerLow: Color(p.layer),
    surfaceContainer: Color(p.layer),
    surfaceContainerHigh: Color(p.layer),
    surfaceContainerHighest: Color(p.layer),
    surfaceTint: Color(p.brand),
    outline: Color(p.muted),
    outlineVariant: Color(p.layer),
  );
}

ThemeData buildTheme({bool dark = false}) {
  final scheme = appColorScheme(dark: dark);
  final textTheme = AppTypography.theme(scheme.onSurface);
  return ThemeData(
    useMaterial3: true,
    fontFamily: AppTypography.family,
    // Keep touch feedback without Android's shader-based sparkle effect.
    splashFactory: InkRipple.splashFactory,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: textTheme,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        enableFeedback: false,
        animationDuration: AppMotion.touch,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: textTheme.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        enableFeedback: false,
        animationDuration: AppMotion.touch,
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        enableFeedback: false,
        animationDuration: AppMotion.touch,
        minimumSize: const Size(48, 48),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.secondaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          color: scheme.onSurface,
          fontFamily: AppTypography.family,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.secondaryContainer,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: textTheme.labelLarge?.copyWith(color: scheme.onSurface),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: scheme.surface),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
