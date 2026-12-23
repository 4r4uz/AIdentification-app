// Abre cada pestaña del panel en modo de depuración, con un Supabase simulado.
// flutter test --platform chrome test/web/presentation/screens
@TestOn('browser')
library;

import 'dart:convert';

import 'package:aidentification_app/supabase/supabase_service.dart';
import 'package:aidentification_app/web/core/theme/app_theme.dart';
import 'package:aidentification_app/web/presentation/screens/admin_dashboard_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final writes = <http.Request>[];
  var allowWrites = true;

  http.Response respond(http.Request request) {
    final table = request.url.pathSegments.last;
    if (table == 'achievements' && !['GET', 'HEAD'].contains(request.method)) {
      writes.add(request);
      return http.Response(
        allowWrites ? '[{"id":1}]' : '[]',
        200,
        request: request,
        headers: {'content-type': 'application/json'},
      );
    }
    final Object body = switch (table) {
      'admin-billing' => {
        'metrics': {'active_subscriptions': 1},
        'items': <Object>[],
        'total_count': 0,
      },
      'achievements' => [
        {
          'id': 1,
          'name': 'Primer avistamiento',
          'description': 'Prueba',
          'requirement_type': 'species',
          'requirement_value': 3,
        },
      ],
      'trivias' => [
        {
          'id': 1,
          'question': '¿Qué ave aparece en el escudo?',
          'category': 'Aves',
          'difficulty': 'facil',
          'options': ['Cóndor', 'Loica'],
          'correct_answer': 0,
          'points': 10,
          'is_active': true,
        },
      ],
      _ => <Object>[],
    };
    final count = body is List ? body.length : 0;
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      request: request,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        'content-range': '0-$count/$count',
      },
    );
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(envString: 'SUPABASE_URL=http://mock.local');
    await Supabase.initialize(
      url: 'http://mock.local',
      publishableKey: 'x',
      httpClient: MockClient((request) async => respond(request)),
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    await SupabaseService().init();
  });

  for (final (tab, expected) in [
    ('Avistamientos', null),
    ('Mapa', null),
    ('Especies', null),
    ('Gamificación', 'Primer avistamiento'),
    ('Usuarios', null),
    ('Suscripciones', null),
  ]) {
    testWidgets('La pestaña $tab abre sin errores', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.theme, home: const AdminDashboardScreen()),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(tab).first);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(tester.takeException(), isNull);
      expect(find.byType(ErrorWidget), findsNothing);
      if (expected != null) expect(find.text(expected), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> openAchievements(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    writes.clear();
    allowWrites = true;
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.theme, home: const AdminDashboardScreen()),
    );
    await settle(tester);
    await tester.tap(find.text('Gamificación').first);
    await settle(tester);
  }

  Future<void> chooseAction(WidgetTester tester, String action) async {
    await tester.tap(find.byTooltip('Acciones del logro'));
    await settle(tester);
    await tester.tap(find.text(action));
    await settle(tester);
  }

  testWidgets('Crea un logro y exige nombre y meta', (tester) async {
    await openAchievements(tester);
    await tester.tap(find.text('Nuevo logro'));
    await settle(tester);
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(find.text('Escribe un nombre para el logro.'), findsOneWidget);
    expect(writes, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Puma');
    await tester.enterText(find.widgetWithText(TextField, 'Meta'), '0');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(find.textContaining('una meta mayor que 0'), findsOneWidget);
    expect(writes, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Meta'), '10');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(writes.single.method, 'POST');
    expect(jsonDecode(writes.single.body), {
      'name': 'Puma',
      'description': '',
      'requirement_type': 'detections',
      'requirement_value': 10,
    });
    expect(find.text('Logro creado correctamente.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('Edita un logro', (tester) async {
    await openAchievements(tester);
    await chooseAction(tester, 'Editar');
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Puma');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(writes.single.method, 'PATCH');
    expect(writes.single.url.queryParameters['id'], 'eq.1');
    expect(jsonDecode(writes.single.body), {
      'name': 'Puma',
      'description': 'Prueba',
      'requirement_type': 'species',
      'requirement_value': 3,
    });
    expect(find.text('Logro actualizado correctamente.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  for (final allowed in [true, false]) {
    testWidgets(
      allowed ? 'Elimina un logro' : 'Avisa si Supabase no eliminó el logro',
      (tester) async {
        await openAchievements(tester);
        allowWrites = allowed;
        await chooseAction(tester, 'Eliminar');
        await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
        await settle(tester);
        expect(writes.single.method, 'DELETE');
        expect(
          find.textContaining(
            allowed
                ? 'Logro eliminado correctamente.'
                : 'No se pudo eliminar el logro.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        await settle(tester);
      },
    );
  }
}
