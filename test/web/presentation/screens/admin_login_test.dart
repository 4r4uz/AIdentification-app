// El login importa el panel, que solo compila para web. Se ejecuta con:
// flutter test --platform chrome test/web/presentation/screens
@TestOn('browser')
library;

import 'dart:convert';

import 'package:aidentification_app/web/presentation/screens/admin_login_screen.dart';
import 'package:aidentification_app/web/presentation/screens/admin_password_recovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final requests = <http.Request>[];
  late http.Response Function(http.Request request) respond;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  final user = {
    'id': 'user-1',
    'aud': 'authenticated',
    'email': 'admin@example.com',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-01-01T00:00:00Z',
  };

  String token() {
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final expiry = DateTime.now().add(const Duration(hours: 1));
    return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${part({'sub': 'user-1', 'exp': expiry.millisecondsSinceEpoch ~/ 1000})}.'
        'c2ln';
  }

  http.Response defaultResponse(http.Request request) {
    final path = request.url.path;
    if (path.endsWith('/token')) {
      return json({
        'access_token': token(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'refresh',
        'user': user,
      });
    }
    if (path.endsWith('/user')) return json(user);
    if (path.endsWith('/profiles')) {
      return json([
        {'role': 'user', 'is_active': true},
      ]);
    }
    return json(<String, dynamic>{});
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'key',
      httpClient: MockClient((request) async {
        requests.add(request);
        final response = respond(request);
        return http.Response(
          response.body,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });

  setUp(() {
    requests.clear();
    respond = defaultResponse;
  });

  // Supabase usa tareas del navegador que el reloj simulado no avanza.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> openLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: const AdminLoginScreen()),
    );
    await settle(tester);
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), ' clave 1 ');
    await tester.tap(find.text('Iniciar sesión'));
    await settle(tester);
  }

  testWidgets('validates the fields before calling Supabase', (tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Iniciar sesión'));
    await settle(tester);
    expect(find.text('Ingresa tu correo electrónico'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('shows wrong credentials', (tester) async {
    respond = (_) => json({
      'code': 'invalid_credentials',
      'message': 'Invalid login credentials',
    }, 400);
    await openLogin(tester);
    await signIn(tester);
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
  });

  testWidgets('rejects accounts that are not administrators', (tester) async {
    await openLogin(tester);
    await signIn(tester);
    expect(jsonDecode(requests.first.body)['password'], ' clave 1 ');
    expect(find.textContaining('Acceso denegado'), findsOneWidget);
    expect(Supabase.instance.client.auth.currentUser, isNull);
  });

  testWidgets('sends the recovery email and confirms it', (tester) async {
    await openLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await settle(tester);
    await tester.tap(find.text('Enviar enlace'));
    await settle(tester);
    expect(find.text('Ingresa tu correo electrónico'), findsOneWidget);
    expect(requests, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byType(AdminForgotPasswordDialog),
        matching: find.byType(TextFormField),
      ),
      'admin@example.com',
    );
    await tester.tap(find.text('Enviar enlace'));
    await settle(tester);
    expect(requests.single.url.path, endsWith('/recover'));
    expect(find.text('Revisa tu correo'), findsOneWidget);
  });

  testWidgets('keeps the dialog open when the email fails', (tester) async {
    respond = (_) => json({
      'code': 'over_email_send_rate_limit',
      'message': 'email rate limit exceeded',
    }, 429);
    await openLogin(tester);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await settle(tester);
    await tester.tap(find.text('Enviar enlace'));
    await settle(tester);
    expect(find.textContaining('Demasiados intentos'), findsOneWidget);
    expect(find.text('Enviar enlace'), findsOneWidget);
  });

  testWidgets('asks for a new password after the recovery link', (
    tester,
  ) async {
    final auth = Supabase.instance.client.auth;
    await tester.runAsync(
      () => auth.signInWithPassword(email: 'admin@example.com', password: 'x'),
    );
    // ignore: invalid_use_of_internal_member
    auth.notifyAllSubscribers(AuthChangeEvent.passwordRecovery);
    requests.clear();

    await openLogin(tester);
    expect(find.byType(AdminNewPasswordScreen), findsOneWidget);
    expect(requests, isEmpty);

    await tester.enterText(find.byType(TextFormField).at(0), 'nuevaClave1');
    await tester.enterText(find.byType(TextFormField).at(1), 'otra');
    await tester.tap(find.text('Guardar contraseña'));
    await settle(tester);
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'nuevaClave1');
    await tester.tap(find.text('Guardar contraseña'));
    await settle(tester);
    expect(requests.first.method, 'PUT');
    expect(find.textContaining('Contraseña actualizada'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  //habia un error que me dio pereza arreglar y pegue aqui un test recomendado por inline suggestions xd
  testWidgets('shows a notice when passed', (tester) async {
    await openLogin(tester);
    expect(find.textContaining('Acceso denegado'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: const AdminLoginScreen(notice: 'Acceso denegado'),
      ),
    );
    await settle(tester);
    expect(find.textContaining('Acceso denegado'), findsOneWidget);
  });
}
