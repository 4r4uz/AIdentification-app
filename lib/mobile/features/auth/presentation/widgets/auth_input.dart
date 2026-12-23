import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';

import '/mobile/core/theme/colors.dart';

/// Límites de longitud usados en los formularios de autenticación.
class AuthLimits {
  AuthLimits._();

  static const int email = 254;
  static const int password = 72;
  static const int username = 20;
  static const int usernameMin = 3;
  static const int newPasswordMin = 8;
}

/// Validaciones de campos (longitud, formato y tipo de dato).
class AuthValidators {
  AuthValidators._();

  static final RegExp _emailRegExp = RegExp(
    r'^[A-Za-z0-9._%+\-]+@(?:[A-Za-z0-9\-]+\.)+[A-Za-z]{2,}$',
  );
  static final RegExp _usernameRegExp = RegExp(r'^[A-Za-z0-9_.]+$');
  static final RegExp _hasLetter = RegExp(r'[A-Za-z]');
  static final RegExp _hasDigit = RegExp(r'\d');

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Ingresa tu correo electrónico';
    if (email.length > AuthLimits.email) {
      return 'Máximo ${AuthLimits.email} caracteres';
    }
    if (!_emailRegExp.hasMatch(email)) {
      return 'Ingresa un correo válido (ej: nombre@correo.com)';
    }
    return null;
  }

  /// Para iniciar sesión solo se exige que no esté vacía y no exceda el máximo,
  /// así no se bloquea a usuarios con contraseñas creadas antes de nuevas reglas.
  static String? loginPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Ingresa tu contraseña';
    if (password.length > AuthLimits.password) {
      return 'Máximo ${AuthLimits.password} caracteres';
    }
    return null;
  }

  static String? newPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Ingresa una contraseña';
    if (password.length < AuthLimits.newPasswordMin) {
      return 'Debe tener al menos ${AuthLimits.newPasswordMin} caracteres';
    }
    if (password.length > AuthLimits.password) {
      return 'Máximo ${AuthLimits.password} caracteres';
    }
    if (!_hasLetter.hasMatch(password) || !_hasDigit.hasMatch(password)) {
      return 'Debe incluir al menos una letra y un número';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    final confirm = value ?? '';
    if (confirm.isEmpty) return 'Confirma tu contraseña';
    if (confirm != original) return 'Las contraseñas no coinciden';
    return null;
  }

  static String? username(String? value) {
    final username = value?.trim() ?? '';
    if (username.isEmpty) return 'Ingresa un nombre de usuario';
    if (username.length < AuthLimits.usernameMin) {
      return 'Debe contener al menos ${AuthLimits.usernameMin} caracteres';
    }
    if (username.length > AuthLimits.username) {
      return 'Máximo ${AuthLimits.username} caracteres';
    }
    if (!_usernameRegExp.hasMatch(username)) {
      return 'Solo letras, números, "_" y "."';
    }
    return null;
  }
}

enum AuthAction { login, register, resetPassword }

/// Traduce cualquier error de autenticación a un mensaje claro para el usuario.
class AuthErrorMessages {
  AuthErrorMessages._();

  static String from(Object error, {required AuthAction action}) {
    String? code;
    int? status;
    String message;

    if (error is AuthException) {
      code = error.code?.toLowerCase();
      status = int.tryParse(error.statusCode ?? '');
      message = error.message.toLowerCase();
    } else {
      message = error.toString().toLowerCase();
    }

    bool has(String text) => message.contains(text);
    bool isCode(String value) => code == value;

    // Red / tiempo de espera
    if (error is TimeoutException || has('timeout') || has('timed out')) {
      return 'La solicitud tardó demasiado. Inténtalo nuevamente.';
    }
    if (has('socketexception') ||
        has('failed host lookup') ||
        has('clientexception') ||
        has('network') ||
        has('connection')) {
      return 'Sin conexión. Revisa tu internet e inténtalo nuevamente.';
    }

    // Credenciales / cuenta
    if (isCode('invalid_credentials') ||
        has('invalid login credentials') ||
        has('invalid credentials')) {
      return 'Correo o contraseña incorrectos.';
    }
    if (isCode('email_not_confirmed') || has('email not confirmed')) {
      return 'Debes confirmar tu correo antes de iniciar sesión. '
          'Revisa tu bandeja de entrada.';
    }
    if (isCode('user_banned') || has('banned')) {
      return 'Esta cuenta está suspendida. Contacta a soporte.';
    }

    // Registro
    if (isCode('user_already_exists') ||
        isCode('email_exists') ||
        has('already registered') ||
        has('already been registered')) {
      return 'Ya existe una cuenta con este correo electrónico.';
    }
    if ((has('username') &&
            (has('duplicate') || has('already') || has('unique'))) ||
        has('23505')) {
      return 'Ese nombre de usuario ya está en uso. Prueba con otro.';
    }
    if (has('database error saving new user')) {
      return 'No se pudo crear la cuenta. Es posible que el nombre de '
          'usuario o el correo ya estén en uso.';
    }
    if (isCode('weak_password') ||
        has('weak password') ||
        has('password should be')) {
      return 'La contraseña es demasiado débil. Usa al menos '
          '${AuthLimits.newPasswordMin} caracteres con letras y números.';
    }
    if (isCode('signup_disabled') || has('signups not allowed')) {
      return 'El registro no está disponible por el momento.';
    }
    if (isCode('validation_failed') ||
        has('unable to validate email') ||
        has('invalid email')) {
      return 'El correo electrónico no es válido.';
    }

    // Límites / servidor
    if (isCode('over_request_rate_limit') ||
        isCode('over_email_send_rate_limit') ||
        status == 429 ||
        has('rate limit') ||
        has('too many')) {
      return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
    }
    if (status != null && status >= 500) {
      return 'El servidor no está disponible. Inténtalo más tarde.';
    }

    switch (action) {
      case AuthAction.login:
        return 'No se pudo iniciar sesión. Inténtalo nuevamente.';
      case AuthAction.register:
        return 'No se pudo crear la cuenta. Inténtalo nuevamente.';
      case AuthAction.resetPassword:
        return 'No se pudo enviar el correo de recuperación. '
            'Inténtalo nuevamente.';
    }
  }
}

/// Banner de error visible en pantalla.
class AuthErrorBanner extends StatelessWidget {
  final String? message;
  final VoidCallback? onDismiss;

  const AuthErrorBanner({super.key, required this.message, this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final errorColor = context.palette.error;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  decoration: BoxDecoration(
                    color: errorColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: errorColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.error_outline_rounded,
                          color: errorColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            message!,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: errorColor),
                          ),
                        ),
                      ),
                      if (onDismiss != null)
                        IconButton(
                          tooltip: 'Cerrar mensaje',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          color: errorColor,
                          onPressed: onDismiss,
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class AuthTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData prefixIcon;
  final bool obscureText;
  final VoidCallback? onToggleVisibility;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool autocorrect;
  final bool enableSuggestions;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.prefixIcon,
    this.obscureText = false,
    this.onToggleVisibility,
    this.validator,
    this.keyboardType,
    this.maxLength,
    this.inputFormatters,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
    this.onChanged,
    this.enabled = true,
    this.autocorrect = true,
    this.enableSuggestions = true,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      inputFormatters: [
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
        ...?inputFormatters,
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(prefixIcon),
        errorMaxLines: 2,
        suffixIcon: onToggleVisibility != null
            ? IconButton(
                tooltip: obscureText
                    ? 'Mostrar contraseña'
                    : 'Ocultar contraseña',
                icon: Icon(
                  obscureText ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: onToggleVisibility,
              )
            : null,
      ),
      validator: validator,
    );
  }
}

class AuthButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onPressed;
  final String text;

  const AuthButton({
    super.key,
    required this.text,
    this.isLoading = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(text),
      ),
    );
  }
}
