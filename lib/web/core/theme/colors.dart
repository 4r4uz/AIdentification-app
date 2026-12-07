import 'package:material_ui/material_ui.dart';

class AppColors {
  static bool _isDark = false;

  static Color background = const Color(0xFFF4F7F1);
  static Color surface = const Color(0xFFFFFFFF);
  static Color surfaceElevated = const Color(0xFFF8FAF7);
  static Color navBackground = const Color(0xFF173D2D);

  static Color divider = const Color(0xFFE2E9E1);

  static Color primary = const Color(0xFF246B4B);
  static Color primaryLight = const Color(0xFFDCEBDD);
  static Color primaryDark = const Color(0xFF194D35);

  static Color accentMagenta = const Color(0xFFD68062);
  static Color accentBlue = const Color(0xFF6E8CA0);
  static Color accentLavender = const Color(0xFFE8EEE2);

  static Color textPrimary = const Color(0xFF1F2D25);
  static Color textSecondary = const Color(0xFF68766D);
  static Color textMuted = const Color(0xFF929D94);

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

    background = Color(isDark ? 0xFF101713 : 0xFFF4F7F1);
    surface = Color(isDark ? 0xFF19211D : 0xFFFFFFFF);
    surfaceElevated = Color(isDark ? 0xFF202A24 : 0xFFF8FAF7);
    navBackground = Color(isDark ? 0xFF0D1511 : 0xFF173D2D);
    divider = Color(isDark ? 0xFF303A35 : 0xFFE2E9E1);
    primary = Color(isDark ? 0xFF69A88A : 0xFF246B4B);
    primaryLight = Color(isDark ? 0xFF263B30 : 0xFFDCEBDD);
    primaryDark = Color(isDark ? 0xFF102019 : 0xFF194D35);
    accentMagenta = Color(isDark ? 0xFFE3977B : 0xFFD68062);
    accentBlue = Color(isDark ? 0xFF91B2C7 : 0xFF6E8CA0);
    accentLavender = Color(isDark ? 0xFF2A352E : 0xFFE8EEE2);
    textPrimary = Color(isDark ? 0xFFEAF0EC : 0xFF1F2D25);
    textSecondary = Color(isDark ? 0xFFADB9B1 : 0xFF68766D);
    textMuted = Color(isDark ? 0xFF829087 : 0xFF929D94);
    success = Color(isDark ? 0xFF6ABF92 : 0xFF2F8C61);
    error = Color(isDark ? 0xFFF07870 : 0xFFC54E49);
    warning = Color(isDark ? 0xFFE0B45C : 0xFFC28A2C);
    info = Color(isDark ? 0xFF83B7D7 : 0xFF4F7D9D);
    confidenceHigh = success;
    confidenceMedium = warning;
    confidenceLow = error;
  }
}
