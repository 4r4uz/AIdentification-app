import 'package:material_ui/material_ui.dart';
import '/mobile/app/navigation/bottom_navigation.dart';
import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/theme_controller.dart';

class AnimalPediaApp extends StatefulWidget {
  const AnimalPediaApp({super.key});

  @override
  State<AnimalPediaApp> createState() => _AnimalPediaAppState();
}

class _AnimalPediaAppState extends State<AnimalPediaApp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _themeFadeController;

  @override
  void initState() {
    super.initState();
    _themeFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    ThemeController.mode.addListener(_onThemeChanged);
  }

  void _onThemeChanged() {
    _themeFadeController.forward(from: 0.0);
    _themeFadeController.reverse();
  }

  @override
  void dispose() {
    ThemeController.mode.removeListener(_onThemeChanged);
    _themeFadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, themeMode, _) => FadeTransition(
        opacity: _themeFadeController,
        child: MaterialApp(
          title: 'AnimalPedia',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const BottomNavigation(),
        ),
      ),
    );
  }
}