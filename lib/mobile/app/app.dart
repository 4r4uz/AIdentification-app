import 'package:aidentification_app/mobile/widgets/animated_splash_screen.dart';
import 'package:material_ui/material_ui.dart';

import '/mobile/app/app_keys.dart';

import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/theme_controller.dart';
import '/mobile/core/theme/palettes.dart';

class AnimalPediaApp extends StatelessWidget {
  const AnimalPediaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppPaletteOption>(
      valueListenable: ThemeController.palette,
      builder: (context, option, _) => ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeController.mode,
        builder: (context, themeMode, _) => MaterialApp(
          title: 'AnimalPedia',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(option),
          darkTheme: AppTheme.dark(option),
          themeMode: themeMode,
          themeAnimationDuration: Duration.zero,
          navigatorKey: appNavigatorKey,
          scaffoldMessengerKey: appMessengerKey,
          home: const AnimatedSplashScreen(),
        ),
      ),
    );
  }
}
