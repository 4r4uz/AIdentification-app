import 'package:material_ui/material_ui.dart';

class AppColors {
  static bool _isDark = false;

  static Color background = const Color(0xFFF7F7F7);
  static Color surface = const Color(0xFFFFFFFF);
  static Color surfaceElevated = const Color(0xFFF4F4F5);
  static Color navBackground = const Color(0xFF202124);

  static Color divider = const Color(0xFFE5E7EB);

  static Color primary = const Color(0xFF2563EB);
  static Color primaryLight = const Color(0xFFDBEAFE);
  static Color primaryDark = const Color(0xFF1D4ED8);

  static Color accentMagenta = const Color(0xFFD68062);
  static Color accentBlue = const Color(0xFF2563EB);
  static Color accentLavender = const Color(0xFFE5E7EB);

  static Color textPrimary = const Color(0xFF171717);
  static Color textSecondary = const Color(0xFF525252);
  static Color textMuted = const Color(0xFF737373);

  static Color success = const Color(0xFF2F8C61);
  static Color error = const Color(0xFFC54E49);
  static Color warning = const Color(0xFFC28A2C);
  static Color info = const Color(0xFF4F7D9D);

  static Color confidenceHigh = const Color(0xFF2F8C61);
  static Color confidenceMedium = const Color(0xFFC28A2C);
  static Color confidenceLow = const Color(0xFFC54E49);

  static void setDarkMode(bool isDark) {
    if (_isDark == isDark) return;
    _isDark = isDark;

    background = Color(isDark ? 0xFF121212 : 0xFFF7F7F7);
    surface = Color(isDark ? 0xFF1E1E1E : 0xFFFFFFFF);
    surfaceElevated = Color(isDark ? 0xFF242424 : 0xFFF4F4F5);
    navBackground = Color(isDark ? 0xFF181818 : 0xFF202124);
    divider = Color(isDark ? 0xFF333333 : 0xFFE5E7EB);
    primary = Color(isDark ? 0xFF60A5FA : 0xFF2563EB);
    primaryLight = Color(isDark ? 0xFF1E3A5F : 0xFFDBEAFE);
    primaryDark = Color(isDark ? 0xFF1D4ED8 : 0xFF1D4ED8);
    accentMagenta = Color(isDark ? 0xFFE3977B : 0xFFD68062);
    accentBlue = Color(isDark ? 0xFF60A5FA : 0xFF2563EB);
    accentLavender = Color(isDark ? 0xFF2F2F2F : 0xFFE5E7EB);
    textPrimary = Color(isDark ? 0xFFF5F5F5 : 0xFF171717);
    textSecondary = Color(isDark ? 0xFFB3B3B3 : 0xFF525252);
    textMuted = Color(isDark ? 0xFF888888 : 0xFF737373);
    success = Color(isDark ? 0xFF6ABF92 : 0xFF2F8C61);
    error = Color(isDark ? 0xFFF07870 : 0xFFC54E49);
    warning = Color(isDark ? 0xFFE0B45C : 0xFFC28A2C);
    info = Color(isDark ? 0xFF83B7D7 : 0xFF4F7D9D);
    confidenceHigh = success;
    confidenceMedium = warning;
    confidenceLow = error;
  }
}
