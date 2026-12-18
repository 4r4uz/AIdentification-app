import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/mobile/core/theme/palettes.dart';

class ThemeController {
  ThemeController._();

  static const _preferenceKey = 'app_theme_mode';
  static const _paletteKey = 'app_palette';
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.light);
  static final ValueNotifier<AppPaletteOption> palette = ValueNotifier(
    AppPaletteOption.atacama,
  );

  static Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    mode.value = switch (preferences.getString(_preferenceKey)) {
      'system' => ThemeMode.system,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.light,
    };
    palette.value = AppPaletteOption.byId(preferences.getString(_paletteKey));
  }

  static Future<void> setMode(ThemeMode themeMode) async {
    mode.value = themeMode;
    final preferences = await SharedPreferences.getInstance();
    final storedValue = switch (themeMode) {
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
    };
    final saved = await preferences.setString(_preferenceKey, storedValue);
    if (!saved) throw StateError('No se pudo guardar el tema seleccionado');
  }

  static Future<void> setPalette(AppPaletteOption option) async {
    palette.value = option;
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_paletteKey, option.id);
    if (!saved) throw StateError('No se pudo guardar la paleta seleccionada');
  }
}
