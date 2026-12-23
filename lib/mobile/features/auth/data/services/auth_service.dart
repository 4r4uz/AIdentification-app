import 'package:supabase_flutter/supabase_flutter.dart';

import '/supabase/supabase_service.dart';
import '/mobile/features/auth/data/models/user_model.dart';

class AuthService {
  final SupabaseService _supabaseService = SupabaseService();

  User? get currentUser => _supabaseService.currentUser;

  bool get isAuthenticated => _supabaseService.isAuthenticated;

  Future<UserModel?> signUp({
    required String email,
    required String password,
    String? username,
  }) async {
    try {
      final response = await _supabaseService.client.auth.signUp(
        email: email,
        password: password,
        data: {
          if (username != null && username.trim().isNotEmpty)
            'username': username.trim(),
        },
      );

      final user = response.user;
      if (user != null) {
        if (user.identities == null || user.identities!.isEmpty) {
          throw const AuthException(
            'Este correo electrónico ya está registrado. '
            'Inicia sesión o recupera tu contraseña.',
          );
        }

        return UserModel(
          id: user.id,
          email: user.email ?? email,
          username: username,
          createdAt: DateTime.parse(user.createdAt),
        );
      }
      return null;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Error en registro: ${e.toString()}');
    }
  }

  Future<UserModel?> verifySignUpOtp({
    required String email,
    required String token,
  }) async {
    try {
      final response = await _supabaseService.client.auth.verifyOTP(
        type: OtpType.signup,
        email: email.trim(),
        token: token.trim(),
      );

      if (response.user != null) {
        final profile = await _supabaseService.client
            .from('profiles')
            .select('is_active')
            .eq('id', response.user!.id)
            .maybeSingle();

        if (profile != null && profile['is_active'] == false) {
          await _supabaseService.signOut();
          throw Exception(
            'Tu cuenta está deshabilitada. Contacta al administrador.',
          );
        }

        return UserModel(
          id: response.user!.id,
          email: response.user!.email ?? email,
          createdAt: DateTime.parse(response.user!.createdAt),
        );
      }
      return null;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Error al verificar el código: ${e.toString()}');
    }
  }

  Future<void> resendSignUpOtp(String email) async {
    try {
      await _supabaseService.client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Error al reenviar el código: ${e.toString()}');
    }
  }

  Future<UserModel?> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _supabaseService.client.auth.signInWithPassword(
      email: email,
      password: password,
    );

    if (response.user != null) {
      return UserModel(
        id: response.user!.id,
        email: response.user!.email ?? email,
        createdAt: DateTime.parse(response.user!.createdAt),
      );
    }
    return null;
  }

  Future<void> signOut() async {
    await _supabaseService.signOut();
  }

  Future<void> resetPassword(String email) async {
    try {
      await _supabaseService.client.auth.resetPasswordForEmail(email);
    } catch (e) {
      throw Exception('Error al restablecer contraseña: ${e.toString()}');
    }
  }

  Future<void> verifyRecoveryOtp({
    required String email,
    required String token,
  }) async {
    try {
      final response = await _supabaseService.client.auth.verifyOTP(
        type: OtpType.recovery,
        email: email.trim(),
        token: token.trim(),
      );

      if (response.session == null) {
        throw const AuthException('Código inválido o expirado.');
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Error al verificar el código: ${e.toString()}');
    }
  }

  Future<void> updatePassword(String newPassword) async {
    try {
      await _supabaseService.client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Error al actualizar la contraseña: ${e.toString()}');
    }
  }

  /// Comprueba la contraseña actual antes de permitir cambios de cuenta.

  /// Se utiliza el correo de la sesión actual para volver a autenticar
  Future<void> verifyCurrentPassword(String password) async {
    final user = _supabaseService.currentUser;

    if (user == null || user.email == null) {
      throw Exception('No existe una sesión activa.');
    }

    await _supabaseService.client.auth.signInWithPassword(
      email: user.email!,
      password: password,
    );
  }

  /// Cambia el nombre de usuario almacenado en profiles.
  Future<void> changeUsername({
    required String currentPassword,
    required String newUsername,
  }) async {
    final username = newUsername.trim();

    await verifyCurrentPassword(currentPassword);

    final user = _supabaseService.currentUser;

    if (user == null) {
      throw Exception('No existe una sesión activa.');
    }

    await _supabaseService.client
        .from('profiles')
        .update({'username': username})
        .eq('id', user.id);
  }

  /// Cambia la contraseña después de comprobar la contraseña actual.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await verifyCurrentPassword(currentPassword);

    await updatePassword(newPassword);
  }

  Future<void> updateProfile({String? username, String? avatarUrl}) async {
    try {
      final user = _supabaseService.currentUser;
      if (user == null) throw Exception('Usuario no autenticado');

      final payload = <String, dynamic>{};
      if (username != null) payload['username'] = username.trim();
      if (avatarUrl != null) payload['avatar_url'] = avatarUrl;
      if (payload.isEmpty) return;

      await _supabaseService.client
          .from('profiles')
          .update(payload)
          .eq('id', user.id);
    } catch (e) {
      throw Exception('Error al actualizar perfil: ${e.toString()}');
    }
  }

  Future<UserModel?> getCurrentUserProfile() async {
    try {
      final user = _supabaseService.currentUser;
      if (user == null) return null;

      final response = await _supabaseService.client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (response == null) return null;
      return UserModel.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  Stream<AuthState> get authStateChanges =>
      _supabaseService.client.auth.onAuthStateChange;
}
