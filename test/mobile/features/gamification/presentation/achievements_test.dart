import 'dart:convert';

import 'package:aidentification_app/mobile/core/theme/app_theme.dart';
import 'package:aidentification_app/mobile/core/theme/theme_controller.dart';
import 'package:aidentification_app/mobile/features/gamification/presentation/screens/achievements_screen.dart';
import 'package:aidentification_app/mobile/features/gamification/presentation/widgets/achievement_widgets.dart';
import 'package:aidentification_app/mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:aidentification_app/supabase/supabase_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var fails = false;
  var isNew = true;

  Map<String, Object?> row(
    int id,
    String name,
    String type,
    int goal,
    int value, {
    bool newly = false,
  }) => {
    'id': id,
    'name': name,
    'description': 'Meta de $goal.',
    'icon_url': null,
    'requirement_type': type,
    'requirement_value': goal,
    'current_value': value,
    'unlocked_at': value >= goal ? '2026-12-22T15:00:00+00:00' : null,
    'newly_unlocked': newly,
  };

  http.Response respond(http.Request request) {
    final path = request.url.path;
    var status = 200;
    Object body = <Object>[];
    if (path.endsWith('/token')) {
      String part(Object value) =>
          base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
      final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
      body = {
        'access_token':
            '${part({'alg': 'HS256'})}.${part({'exp': expiry, 'sub': 'u1'})}.x',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'r',
        'user': {
          'id': 'u1',
          'aud': 'authenticated',
          'app_metadata': <String, Object>{},
          'user_metadata': {'username': 'Matías'},
          'created_at': '2026-01-01T00:00:00Z',
        },
      };
    } else if (path.endsWith('/get_my_achievements')) {
      status = fails ? 500 : 200;
      body = fails
          ? {'message': 'falla'}
          : [
              row(1, 'Primer avistamiento', 'detections', 1, 4, newly: isNew),
              row(2, 'Observador de terreno', 'detections', 5, 4),
              row(3, 'Coleccionista', 'species', 3, 3),
            ];
    } else if (path.endsWith('/get_my_game_progress')) {
      body = [
        {
          'total_xp': 120,
          'mastered_questions': 1,
          'total_attempts': 3,
          'correct_attempts': 2,
        },
      ];
    }
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      request: request,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  setUpAll(() async {
    // Con la fuente de prueba de Flutter, más ancha, los textos no caben.
    await (FontLoader(AppTheme.fontFamily)..addFont(
          rootBundle.load(
            'assets/fonts/plusJakartaSans/static/PlusJakartaSans-Regular.ttf',
          ),
        ))
        .load();
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(envString: 'SUPABASE_URL=http://mock.local');
    await Supabase.initialize(
      url: 'http://mock.local',
      publishableKey: 'x',
      httpClient: MockClient((request) async => respond(request)),
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    await SupabaseService().init();
    await Supabase.instance.client.auth.signInWithPassword(
      email: 'a@b.cl',
      password: 'x',
    );
  });

  setUp(() {
    fails = false;
    isNew = true;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(ThemeController.palette.value),
        home: home,
      ),
    );
    await settle(tester);
  }

  testWidgets('Muestra los logros obtenidos y el avance del resto', (
    tester,
  ) async {
    await open(tester, const AchievementsScreen());
    expect(find.text('2 de 3 obtenidos'), findsOneWidget);
    expect(find.text('4 de 5 avistamientos'), findsOneWidget);
    expect(find.textContaining('Obtenido el'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Permite reintentar si Supabase falla', (tester) async {
    fails = true;
    await open(tester, const AchievementsScreen());
    expect(find.text('No se pudieron cargar los logros'), findsOneWidget);

    fails = false;
    await tester.tap(find.text('Reintentar'));
    await settle(tester);
    expect(find.text('Coleccionista'), findsOneWidget);
  });

  testWidgets('Avisa solo cuando el logro es nuevo y no propaga errores', (
    tester,
  ) async {
    await open(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => announceNewAchievements(context),
            child: const Text('Guardar'),
          ),
        ),
      ),
    );
    isNew = false;
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);

    fails = true;
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);

    fails = false;
    isNew = true;
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(
      find.text('¡Logro desbloqueado! Primer avistamiento'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ver'));
    await settle(tester);
    expect(find.byType(AchievementsScreen), findsOneWidget);
  });

  testWidgets('El perfil resume los logros y abre la lista', (tester) async {
    isNew = false;
    await open(tester, const ProfileScreen());
    expect(find.text('2 de 3 obtenidos'), findsOneWidget);
    await tester.tap(find.text('2 de 3 obtenidos'));
    await settle(tester);
    expect(find.byType(AchievementsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
