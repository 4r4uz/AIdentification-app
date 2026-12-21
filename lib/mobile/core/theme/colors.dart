import 'package:material_ui/material_ui.dart';

/// Reglas de uso:
/// - [primary] se usa para RELLENOS (botones, indicadores, marcadores) y
///   siempre con [onPrimary] encima.
/// - [accent] se usa para TEXTO e ICONOS pequeños de color (enlaces, tabs
///   activos, etiquetas). Cumple contraste AA sobre las superficies.

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color accent;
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
    required this.onPrimary,
    required this.primarySoft,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.error,
    required this.warning,
    required this.cameraSurface,
    required this.cameraForeground,
  });

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? primarySoft,
    Color? accent,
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
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      accent: accent ?? this.accent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      cameraSurface: cameraSurface ?? this.cameraSurface,
      cameraForeground: cameraForeground ?? this.cameraForeground,
    );
  }

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: _mix(background, other.background, t),
      surface: _mix(surface, other.surface, t),
      surfaceMuted: _mix(surfaceMuted, other.surfaceMuted, t),
      border: _mix(border, other.border, t),
      primary: _mix(primary, other.primary, t),
      onPrimary: _mix(onPrimary, other.onPrimary, t),
      primarySoft: _mix(primarySoft, other.primarySoft, t),
      accent: _mix(accent, other.accent, t),
      textPrimary: _mix(textPrimary, other.textPrimary, t),
      textSecondary: _mix(textSecondary, other.textSecondary, t),
      success: _mix(success, other.success, t),
      error: _mix(error, other.error, t),
      warning: _mix(warning, other.warning, t),
      cameraSurface: _mix(cameraSurface, other.cameraSurface, t),
      cameraForeground: _mix(cameraForeground, other.cameraForeground, t),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
