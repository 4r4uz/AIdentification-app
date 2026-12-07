import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'colors.dart';

class WebThemeController {
  WebThemeController._();

  static const _preferenceKey = 'web_admin_theme_mode';
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.light);

  static Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final themeMode = switch (preferences.getString(_preferenceKey)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    AppColors.setDarkMode(_isDark(themeMode));
    mode.value = themeMode;
  }

  static Future<void> setMode(ThemeMode themeMode) async {
    final storedValue = switch (themeMode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };

    final previousMode = mode.value;
    AppColors.setDarkMode(_isDark(themeMode));
    mode.value = themeMode;

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(_preferenceKey, storedValue);
      if (!saved) throw StateError('No se pudo guardar el tema seleccionado');
    } catch (error, stackTrace) {
      AppColors.setDarkMode(_isDark(previousMode));
      mode.value = previousMode;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'admin theme controller',
          context: ErrorDescription('while persisting the selected theme'),
        ),
      );
    }
  }

  static bool _isDark(ThemeMode themeMode) {
    return themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
  }

  static Future<void> toggle() {
    return setMode(
      mode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}
