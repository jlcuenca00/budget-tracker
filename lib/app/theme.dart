import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const background = Color(0xFFFFF8F1);
  static const ink = Color(0xFF29241F);
  static const muted = Color(0xFF6F655B);
  static const primary = Color(0xFFC84317);
  static const green = Color(0xFF35543A);
  static const pale = Color(0xFFE1ECAD);
  static const peach = Color(0xFFFFE1CF);
  static const lavender = Color(0xFFE9E1F5);
  static const border = Color(0xFFE5DCD2);
  static const expense = Color(0xFF9B3F29);
}

ThemeData buildTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: AppColors.background,
  colorScheme: ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondaryContainer: AppColors.pale,
    onSecondaryContainer: AppColors.ink,
    surface: AppColors.background,
    onSurface: AppColors.ink,
    error: AppColors.expense,
  ),
  textTheme: ThemeData.light().textTheme.apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  ),
  dividerColor: AppColors.border,
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      shape: const StadiumBorder(),
      textStyle: ThemeData.light().textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
    ),
  ),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: AppColors.primary,
    foregroundColor: Colors.white,
    elevation: 0,
    shape: StadiumBorder(),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: AppColors.background,
    indicatorColor: AppColors.pale,
    labelTextStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    ),
    iconTheme: const WidgetStatePropertyAll(
      IconThemeData(color: AppColors.ink, size: 23),
    ),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: Colors.white,
    selectedColor: AppColors.pale,
    side: BorderSide.none,
    shape: const StadiumBorder(),
    labelStyle: const TextStyle(color: AppColors.ink),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: AppColors.background,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
  ),
);
