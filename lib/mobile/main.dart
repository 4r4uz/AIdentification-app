import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/mobile/app/app.dart';
import '/supabase/bootstrap.dart';
import '/mobile/core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrap();
  await ThemeController.load();
  runApp(const ProviderScope(child: AnimalPediaApp()));
}
