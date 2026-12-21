import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart';

import '/mobile/app/app.dart';
import '/supabase/bootstrap.dart';
import '/mobile/core/theme/theme_controller.dart';

Future<void> main() async {
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  WidgetsFlutterBinding.ensureInitialized();
  await RiveNative.init();
  await bootstrap();
  await ThemeController.load();
  runApp(const ProviderScope(child: AnimalPediaApp()));
}
