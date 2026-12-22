import 'package:material_ui/material_ui.dart';

/// Colores del panel web.
///
/// Usa los mismos valores de la paleta violeta de la app móvil
/// (`AppPaletteOption.violet`), en claro y oscuro.
class AppColors {
  static bool _isDark = false;

  static Color background = const Color(0xFFF7F5FA);
  static Color surface = const Color(0xFFFFFFFF);
  static Color surfaceElevated = const Color(0xFFEEE9F5);
  static Color navBackground = const Color(0xFF201B2B);

  static Color divider = const Color(0xFFDDD5E8);

  static Color primary = const Color(0xFF5B2DB8);
  static Color onPrimary = const Color(0xFFFFFFFF);
  static Color primaryLight = const Color(0xFFEDE7F8);
  static Color primaryDark = const Color(0xFF5B2DB8);

  static Color accentMagenta = const Color(0xFFD68062);
  static Color accentBlue = const Color(0xFF5B2DB8);
  static Color accentLavender = const Color(0xFFEDE7F8);

  static Color textPrimary = const Color(0xFF201B2B);
  static Color textSecondary = const Color(0xFF5B5365);
  static Color textMuted = const Color(0xFF5B5365);

  static Color success = const Color(0xFF176B49);
  static Color error = const Color(0xFFB42335);
  static Color warning = const Color(0xFF8A5200);
  static Color info = const Color(0xFF4F7D9D);

  static Color confidenceHigh = const Color(0xFF176B49);
  static Color confidenceMedium = const Color(0xFF8A5200);
  static Color confidenceLow = const Color(0xFFB42335);

  static void setDarkMode(bool isDark) {
    if (_isDark == isDark) return;
    _isDark = isDark;

    background = Color(isDark ? 0xFF100D18 : 0xFFF7F5FA);
    surface = Color(isDark ? 0xFF191423 : 0xFFFFFFFF);
    surfaceElevated = Color(isDark ? 0xFF211A2D : 0xFFEEE9F5);
    navBackground = Color(isDark ? 0xFF191423 : 0xFF201B2B);
    divider = Color(isDark ? 0xFF2E2640 : 0xFFDDD5E8);
    primary = Color(isDark ? 0xFF8B5CF6 : 0xFF5B2DB8);
    onPrimary = Color(isDark ? 0xFF100D18 : 0xFFFFFFFF);
    primaryLight = Color(isDark ? 0xFF2A2043 : 0xFFEDE7F8);
    primaryDark = Color(isDark ? 0xFF8B5CF6 : 0xFF5B2DB8);
    accentMagenta = Color(isDark ? 0xFFE3977B : 0xFFD68062);
    accentBlue = Color(isDark ? 0xFF8B5CF6 : 0xFF5B2DB8);
    accentLavender = Color(isDark ? 0xFF2A2043 : 0xFFEDE7F8);
    textPrimary = Color(isDark ? 0xFFF3EFFA : 0xFF201B2B);
    textSecondary = Color(isDark ? 0xFFB9B1C9 : 0xFF5B5365);
    textMuted = Color(isDark ? 0xFFB9B1C9 : 0xFF5B5365);
    success = Color(isDark ? 0xFF55D6A0 : 0xFF176B49);
    error = Color(isDark ? 0xFFFF7D89 : 0xFFB42335);
    warning = Color(isDark ? 0xFFFFCC70 : 0xFF8A5200);
    info = Color(isDark ? 0xFF83B7D7 : 0xFF4F7D9D);
    confidenceHigh = success;
    confidenceMedium = warning;
    confidenceLow = error;
  }
}
