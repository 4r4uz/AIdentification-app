import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/mobile/app/app_keys.dart';

class AccountStatusWatcher with WidgetsBindingObserver {
  AccountStatusWatcher._();
  static final AccountStatusWatcher instance = AccountStatusWatcher._();

  static const _disabledMessage =
      'Tu cuenta fue deshabilitada por un administrador. '
      'Contacta al equipo si crees que es un error.';

  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _channel;
  String? _watchedUserId;
  bool _started = false;
  bool _isSigningOut = false;

  SupabaseClient get _client => Supabase.instance.client;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _authSubscription = _client.auth.onAuthStateChange.listen(
      (state) => _syncSubscription(state.session?.user.id),
    );
    _syncSubscription(_client.auth.currentUser?.id);
    unawaited(checkNow());
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _stopListening();
    _started = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(checkNow());
  }

  void _stopListening() {
    final channel = _channel;
    _channel = null;
    _watchedUserId = null;
    if (channel != null) unawaited(_client.removeChannel(channel));
  }

  void _syncSubscription(String? userId) {
    if (userId == _watchedUserId) return;
    _stopListening();
    if (userId == null) return;

    _watchedUserId = userId;
    _channel = _client
        .channel('account-status-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.newRecord['is_active'] == false) {
              unawaited(_forceSignOut());
            }
          },
        )
        .subscribe();
  }

  Future<void> checkNow() async {
    final user = _client.auth.currentUser;
    if (user == null || _isSigningOut) return;

    try {
      final profile = await _client
          .from('profiles')
          .select('is_active')
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 15));
      if (profile != null && profile['is_active'] == false) {
        await _forceSignOut();
      }
    } on AuthException catch (error) {
      debugPrint('[Cuenta] Sesión no válida: ${error.message}');
      if (error.code == 'user_banned' ||
          error.code == 'session_not_found' ||
          error.code == 'refresh_token_not_found') {
        await _forceSignOut();
      }
    } catch (error) {
      debugPrint('[Cuenta] No se pudo verificar el estado: $error');
    }
  }

  Future<void> _forceSignOut() async {
    if (_isSigningOut) return;
    _isSigningOut = true;
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (error) {
      debugPrint('[Cuenta] Error al cerrar la sesión: $error');
    } finally {
      _isSigningOut = false;
    }

    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    appMessengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text(_disabledMessage),
        duration: Duration(seconds: 8),
      ),
    );
  }
}
