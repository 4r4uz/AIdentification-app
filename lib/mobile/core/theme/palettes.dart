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
      surfaceMuted: Color(0xFFEADFD0),
      border: Color(0xFFD9CBB8),
      primary: Color(0xFFB4492A),
      primarySoft: Color(0xFFFAEAE0),
      textPrimary: Color(0xFF2A211C),
      textSecondary: Color(0xFF6E6157),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color.fromARGB(255, 24, 24, 24),
      surface: Color(0xFF2A211C),
      surfaceMuted: Color(0xFF3A2E27),
      border: Color(0xFF4D3E34),
      primary: Color(0xFFE08A62),
      primarySoft: Color(0xFF3B2A22),
      textPrimary: Color(0xFFF4EBE1),
      textSecondary: Color(0xFFB8A99A),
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
      surfaceMuted: Color(0xFFE1EAEA),
      border: Color(0xFFC6D4D6),
      primary: Color(0xFF17606E),
      primarySoft: Color(0xFFD8EBEE),
      textPrimary: Color(0xFF14262B),
      textSecondary: Color(0xFF52676C),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color.fromARGB(255, 24, 24, 24),
      surface: Color(0xFF18282C),
      surfaceMuted: Color(0xFF223439),
      border: Color(0xFF33494F),
      primary: Color(0xFF5FB5C4),
      primarySoft: Color(0xFF1B3A40),
      textPrimary: Color(0xFFEAF3F4),
      textSecondary: Color(0xFF9FB6BA),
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
      surfaceMuted: Color(0xFFF1E5E0),
      border: Color(0xFFE0CFC8),
      primary: Color(0xFFA3213F),
      primarySoft: Color(0xFFF7DDE3),
      textPrimary: Color(0xFF2B1D20),
      textSecondary: Color(0xFF75595F),
      success: Color(0xFF2E8B57),
      error: Color(0xFFC0392B),
      warning: Color(0xFFD9822B),
      cameraSurface: _cameraSurface,
      cameraForeground: _cameraForeground,
    ),
    dark: AppPalette(
      background: Color.fromARGB(255, 24, 24, 24),
      surface: Color(0xFF2B1D21),
      surfaceMuted: Color(0xFF3A272C),
      border: Color(0xFF4F373D),
      primary: Color(0xFFE4718A),
      primarySoft: Color(0xFF3D2229),
      textPrimary: Color(0xFFF6EAEC),
      textSecondary: Color(0xFFBDA3A9),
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