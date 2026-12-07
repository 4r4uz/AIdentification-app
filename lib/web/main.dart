import 'package:material_ui/material_ui.dart';

import '/supabase/bootstrap.dart';
import 'app/admin_app.dart';
import 'core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrap();
  await WebThemeController.load();
  runApp(const AdminApp());
}
