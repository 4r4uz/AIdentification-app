import 'package:material_ui/material_ui.dart';

import 'colors.dart';

class AppTheme {
  static const double cardRadius = 16;
  static const double buttonRadius = 12;
  static const EdgeInsets cardPadding = EdgeInsets.all(20);

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      brightness: Brightness.light,
      surface: AppColors.surface,
      error: AppColors.error,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerColor: AppColors.divider,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceElevated,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),
    ),
  );

  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF100D18),
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      brightness: Brightness.dark,
      surface: const Color(0xFF191423),
      error: AppColors.error,
    ),
    cardColor: const Color(0xFF191423),
    canvasColor: const Color(0xFF100D18),
    dividerColor: const Color(0xFF2E2640),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF100D18),
      foregroundColor: Color(0xFFF3EFFA),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF211A2D),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: Color(0xFF2E2640)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF8B5CF6),
        foregroundColor: const Color(0xFF100D18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),
    ),
  );

  static BoxDecoration cardDecoration() => BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(cardRadius),
    border: Border.all(color: AppColors.divider.withValues(alpha: 0.8)),
    boxShadow: const [
      BoxShadow(color: Color(0x08000000), blurRadius: 18, offset: Offset(0, 5)),
    ],
  );

  static TextStyle headingStyle() => TextStyle(
    color: AppColors.textPrimary,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  static TextStyle bodyStyle() =>
      TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4);
}
