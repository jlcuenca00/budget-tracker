import 'package:material_ui/material_ui.dart';

import 'motion.dart';

abstract final class AppColors {
  static const background = Color(0xFFFAF7F2);
  static const ink = Color(0xFF29241F);
  static const muted = Color(0xFF6F655B);
  static const primary = Color(0xFFA8473A);
  static const green = Color(0xFF28654B);
  static const pale = Color(0xFFE1EDE3);
  static const peach = Color(0xFFF3E3DD);
  static const lavender = Color(0xFFE9E1F5);
  static const border = Color(0xFFE5DCD2);
  static const expense = Color(0xFF9B3F29);
}

ThemeData buildTheme({bool dark = false}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? const Color(0xFFFFA799) : AppColors.primary,
    onPrimary: dark ? const Color(0xFF3A1D0B) : Colors.white,
    surface: dark ? const Color(0xFF292522) : AppColors.background,
    onSurface: dark ? const Color(0xFFF1EEE8) : AppColors.ink,
    secondaryContainer: dark ? const Color(0xFF2E4238) : AppColors.pale,
    onSecondaryContainer: dark ? const Color(0xFFDDECB3) : AppColors.ink,
    tertiaryContainer: dark ? const Color(0xFF49332D) : AppColors.peach,
    onTertiaryContainer: dark ? const Color(0xFFFFD9C5) : AppColors.ink,
    primaryContainer: dark ? const Color(0xFF373448) : AppColors.lavender,
    onPrimaryContainer: dark ? const Color(0xFFEAE1FA) : AppColors.ink,
  );
  return ThemeData(
    useMaterial3: true,
    // Keep touch feedback without Android's shader-based sparkle effect.
    splashFactory: InkRipple.splashFactory,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: (dark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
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
        textStyle: (dark ? ThemeData.dark() : ThemeData.light())
            .textTheme
            .labelLarge
            ?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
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
      labelStyle: (dark ? ThemeData.dark() : ThemeData.light())
          .textTheme
          .labelLarge
          ?.copyWith(color: scheme.onSurface),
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
