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
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),
    ),
  );

  static ThemeData get darkTheme => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF101713),
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
      surface: const Color(0xFF19211D),
      error: AppColors.error,
    ),
    cardColor: const Color(0xFF19211D),
    canvasColor: const Color(0xFF101713),
    dividerColor: const Color(0xFF303A35),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF101713),
      foregroundColor: Color(0xFFEAF0EC),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF19211D),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: Color(0xFF303A35)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        borderSide: BorderSide(color: Color(0xFF69A88A), width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF69A88A),
        foregroundColor: const Color(0xFF102019),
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
      BoxShadow(color: Color(0x080F2D1D), blurRadius: 18, offset: Offset(0, 5)),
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
