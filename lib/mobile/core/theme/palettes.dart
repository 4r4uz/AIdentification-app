import 'package:material_ui/material_ui.dart';

import '/mobile/core/theme/colors.dart';

const _cameraSurface = Color(0xB3000000);
const _cameraForeground = Color(0xFFFFFFFF);

class AppPaletteOption {
  final String id;
  final String name;
  final String description;
  final AppPalette light;
  final AppPalette dark;

  const AppPaletteOption({
    required this.id,
    required this.name,
    required this.description,
    required this.light,
    required this.dark,
  });

  /// Violet Core: Paleta por defecto.
  static const violet = AppPaletteOption(
    id: 'violet',
    name: 'Violeta',
    description: 'Identidad AnimalPedia',
    light: AppPalette(
      background: Color(0xFFF7F5FA),
      surface: Color(0xFFFFFFFF),
      surfaceMuted: Color(0xFFEEE9F5),
      border: Color(0xFFDDD5E8),
      primary: Color(0xFF5B2DB8),
      onPrimary: Color(0xFFFFFFFF),
      primarySoft: Color(0xFFEDE7F8),
      accent: Color(0xFF5B2DB8),
      textPrimary: Color(0xFF201B2B),
      textSecondary: Color(0xFF5B5365),
      success: Color(0xFF176B49),
      error: Color(0xFFB42335),
      warning: Color(0xFF8A5200),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color(0xFF100D18),
      surface: Color(0xFF191423),
      surfaceMuted: Color(0xFF211A2D),
      border: Color(0xFF2E2640),
      primary: Color(0xFF8B5CF6),
      onPrimary: Color(0xFF100D18),
      primarySoft: Color(0xFF2A2043),
      accent: Color(0xFFC4A7FF),
      textPrimary: Color(0xFFF3EFFA),
      textSecondary: Color(0xFFB9B1C9),
      success: Color(0xFF55D6A0),
      error: Color(0xFFFF7D89),
      warning: Color(0xFFFFCC70),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
  );

  /// Graphite Tech
  static const graphite = AppPaletteOption(
    id: 'graphite',
    name: 'Grafito',
    description: 'Neutra con acento violeta',
    light: AppPalette(
      background: Color(0xFFF4F5F7),
      surface: Color(0xFFFFFFFF),
      surfaceMuted: Color(0xFFE9ECF2),
      border: Color(0xFFD6DBE5),
      primary: Color(0xFF5B2DB8),
      onPrimary: Color(0xFFFFFFFF),
      primarySoft: Color(0xFFEDE8F7),
      accent: Color(0xFF5B2DB8),
      textPrimary: Color(0xFF1C2028),
      textSecondary: Color(0xFF566070),
      success: Color(0xFF176B49),
      error: Color(0xFFB42335),
      warning: Color(0xFF8A5200),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color(0xFF12141B),
      surface: Color(0xFF1B1F29),
      surfaceMuted: Color(0xFF242A36),
      border: Color(0xFF323A49),
      primary: Color(0xFF9A72FF),
      onPrimary: Color(0xFF12141B),
      primarySoft: Color(0xFF2D2A4A),
      accent: Color(0xFFB9A4FF),
      textPrimary: Color(0xFFF4F5F7),
      textSecondary: Color(0xFFB8BBC6),
      success: Color(0xFF55D6A0),
      error: Color(0xFFFF7D89),
      warning: Color(0xFFFFCC70),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
  );

  static const all = [violet, graphite];

  static AppPaletteOption byId(String? id) =>
      all.firstWhere((option) => option.id == id, orElse: () => violet);
}
