import 'package:material_ui/material_ui.dart';

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color primary;
  final Color primarySoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color error;
  final Color warning;
  final Color cameraSurface;
  final Color cameraForeground;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.primary,
    required this.primarySoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.error,
    required this.warning,
    required this.cameraSurface,
    required this.cameraForeground,
  });

  static const light = AppPalette(
    background: Color(0xFFF7F5F0),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEFEBE3),
    border: Color(0xFFD8D2C8),
    primary: Color(0xFF3A7D44),
    primarySoft: Color(0xFFE8F0E9),
    textPrimary: Color(0xFF2B2B2B),
    textSecondary: Color(0xFF6B6B6B),
    success: Color(0xFF2E8B57),
    error: Color(0xFFC0392B),
    warning: Color(0xFFD9822B),
    cameraSurface: Color(0xB3000000),
    cameraForeground: Color(0xFFFFFFFF),
  );

  static const dark = AppPalette(
    background: Color(0xFF1E1B18),
    surface: Color(0xFF2A2622),
    surfaceMuted: Color(0xFF3A342E),
    border: Color(0xFF4A423A),
    primary: Color(0xFF5AA96F),
    primarySoft: Color(0xFF2F3A30),
    textPrimary: Color(0xFFF3EFE9),
    textSecondary: Color(0xFFB0A89C),
    success: Color(0xFF4ECD8B),
    error: Color(0xFFE06C5C),
    warning: Color(0xFFF0A64E),
    cameraSurface: Color(0xB3000000),
    cameraForeground: Color(0xFFFFFFFF),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? primary,
    Color? primarySoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? success,
    Color? error,
    Color? warning,
    Color? cameraSurface,
    Color? cameraForeground,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      cameraSurface: cameraSurface ?? this.cameraSurface,
      cameraForeground: cameraForeground ?? this.cameraForeground,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      cameraSurface: Color.lerp(cameraSurface, other.cameraSurface, t)!,
      cameraForeground: Color.lerp(
        cameraForeground,
        other.cameraForeground,
        t,
      )!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
