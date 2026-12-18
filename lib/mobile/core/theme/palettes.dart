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

  static const atacama = AppPaletteOption(
    id: 'atacama',
    name: 'Atacama',
    description: 'Terracota y arena',
    light: AppPalette(
      background: Color(0xFFF6EFE6),
      surface: Color(0xFFFFFFFF),
      surfaceMuted: Color(0xFFECE6DD),
      border: Color(0xFFDDD6CC),
      primary: Color(0xFFB4492A),
      primarySoft: Color(0xFFF8EFEC),
      textPrimary: Color(0xFF202020),
      textSecondary: Color(0xFF5C5C5C),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color(0xFF181818),
      surface: Color(0xFF232323),
      surfaceMuted: Color(0xFF2E2E2E),
      border: Color(0xFF3D3D3D),
      primary: Color(0xFFE08A62),
      primarySoft: Color(0xFF362D29),
      textPrimary: Color(0xFFF2F2F2),
      textSecondary: Color(0xFFA9A9A9),
      success: Color(0xFF4ECD8B),
      error: Color(0xFFE06C5C),
      warning: Color(0xFFF0A64E),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
  );

  static const patagonia = AppPaletteOption(
    id: 'patagonia',
    name: 'Patagonia',
    description: 'Azul petróleo',
    light: AppPalette(
      background: Color(0xFFF2F6F6),
      surface: Color(0xFFFFFFFF),
      surfaceMuted: Color(0xFFE6ECEC),
      border: Color(0xFFD3DADB),
      primary: Color(0xFF17606E),
      primarySoft: Color(0xFFEAF1F2),
      textPrimary: Color(0xFF202020),
      textSecondary: Color(0xFF5C5C5C),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color(0xFF181818),
      surface: Color(0xFF232323),
      surfaceMuted: Color(0xFF2E2E2E),
      border: Color(0xFF3D3D3D),
      primary: Color(0xFF5FB5C4),
      primarySoft: Color(0xFF293233),
      textPrimary: Color(0xFFF2F2F2),
      textSecondary: Color(0xFFA9A9A9),
      success: Color(0xFF4ECD8B),
      error: Color(0xFFE06C5C),
      warning: Color(0xFFF0A64E),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
  );

  static const copihue = AppPaletteOption(
    id: 'copihue',
    name: 'Copihue',
    description: 'Rojo vino',
    light: AppPalette(
      background: Color(0xFFFBF6F3),
      surface: Color(0xFFFFFFFF),
      surfaceMuted: Color(0xFFF1ECE9),
      border: Color(0xFFE2DAD6),
      primary: Color(0xFFA3213F),
      primarySoft: Color(0xFFF7EBEE),
      textPrimary: Color(0xFF202020),
      textSecondary: Color(0xFF5C5C5C),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color(0xFF181818),
      surface: Color(0xFF232323),
      surfaceMuted: Color(0xFF2E2E2E),
      border: Color(0xFF3D3D3D),
      primary: Color(0xFFE4718A),
      primarySoft: Color(0xFF362B2D),
      textPrimary: Color(0xFFF2F2F2),
      textSecondary: Color(0xFFA9A9A9),
      success: Color(0xFF4ECD8B),
      error: Color(0xFFE06C5C),
      warning: Color(0xFFF0A64E),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
  );

  static const all = [atacama, patagonia, copihue];

  static AppPaletteOption byId(String? id) =>
      all.firstWhere((option) => option.id == id, orElse: () => atacama);
}