import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/colors.dart';
import 'admin_login_screen.dart';

const Duration adminAuthTimeout = Duration(seconds: 20);

const int adminRecoveryCodeLength = 6;

const int adminRecoveryResendSeconds = 120;

final RegExp _emailRegExp = RegExp(
  r'^[A-Za-z0-9._%+\-]+@(?:[A-Za-z0-9\-]+\.)+[A-Za-z]{2,}$',
);

String? validateAdminEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Ingresa tu correo electrónico';
  if (!_emailRegExp.hasMatch(email)) {
    return 'Ingresa un correo válido (ej: nombre@correo.com)';
  }
  return null;
}

String? validateAdminNewPassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Ingresa una contraseña';
  if (password.length < 8) return 'Debe tener al menos 8 caracteres';
  if (password.length > 72) return 'Máximo 72 caracteres';
  if (!password.contains(RegExp(r'[A-Za-z]')) ||
      !password.contains(RegExp(r'\d'))) {
    return 'Debe incluir al menos una letra y un número';
  }
  return null;
}

String? validateAdminRecoveryCode(String? value) {
  final code = value?.trim() ?? '';
  if (code.length != adminRecoveryCodeLength) {
    return 'Ingresa los $adminRecoveryCodeLength dígitos enviados a tu correo.';
  }
  return null;
}

String adminAuthErrorMessage(Object error, {required String fallback}) {
  if (error is TimeoutException) {
    return 'La solicitud tardó demasiado. Inténtalo nuevamente.';
  }
  if (error is! AuthException) {
    return 'Sin conexión con el servidor. Revisa tu internet e inténtalo '
        'nuevamente.';
  }

  final message = error.message.toLowerCase();
  switch (error.code) {
    case 'invalid_credentials':
      return 'Correo o contraseña incorrectos.';
    case 'email_not_confirmed':
      return 'Debes confirmar tu correo antes de iniciar sesión.';
    case 'user_banned':
      return 'Esta cuenta está suspendida. Contacta al administrador.';
    case 'otp_expired':
      return 'El código es inválido o venció. Solicita uno nuevo.';
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
    case 'email_address_not_authorized':
      return 'El servicio de correo del proyecto no puede enviar a esta '
          'dirección. Contacta al equipo.';
    case 'same_password':
      return 'La nueva contraseña debe ser distinta de la anterior.';
    case 'weak_password':
      return 'La contraseña es demasiado débil. Prueba con una más larga.';
  }
  if (message.contains('invalid login credentials')) {
    return 'Correo o contraseña incorrectos.';
  }
  if (message.contains('token has expired') ||
      message.contains('otp_expired')) {
    return 'El código es inválido o venció. Solicita uno nuevo.';
  }
  if (error.statusCode == '429') {
    return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
  }
  if (error is AuthRetryableFetchException) {
    return 'No se pudo contactar al servidor. Revisa tu conexión e inténtalo '
        'nuevamente.';
  }
  return fallback;
}

InputDecoration adminAuthInputDecoration({
  required String label,
  required IconData icon,
  Widget? suffixIcon,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
    prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AppColors.surface,
    errorMaxLines: 2,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    enabledBorder: border(AppColors.divider),
    disabledBorder: border(AppColors.divider),
    focusedBorder: border(AppColors.primary, 2),
    errorBorder: border(AppColors.error),
    focusedErrorBorder: border(AppColors.error, 2),
  );
}

class AdminAuthCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const AdminAuthCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isNarrow = MediaQuery.sizeOf(context).width < 480;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 22 : 40,
                vertical: isNarrow ? 28 : 40,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.divider),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 32,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.pets_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'AnimalPedia',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 28),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminAuthBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const AdminAuthBanner({
    super.key,
    required this.message,
    this.isError = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.success;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminAuthButton extends StatelessWidget {
  final String label;
  final String loadingLabel;
  final bool isLoading;
  final VoidCallback onPressed;

  const AdminAuthButton({
    super.key,
    required this.label,
    required this.loadingLabel,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        backgroundColor: AppColors.primary,
        foregroundColor: onPrimary,
        disabledBackgroundColor: AppColors.surfaceElevated,
        disabledForegroundColor: AppColors.textSecondary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      child: isLoading
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(child: Text(loadingLabel)),
              ],
            )
          : Text(label),
    );
  }
}

class AdminForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;

  const AdminForgotPasswordDialog({super.key, this.initialEmail = ''});

  @override
  State<AdminForgotPasswordDialog> createState() =>
      _AdminForgotPasswordDialogState();
}

class _AdminForgotPasswordDialogState extends State<AdminForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  bool _isSending = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_isSending || !_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(email)
          .timeout(adminAuthTimeout);
    } catch (error) {
      debugPrint('[AdminLogin] Error al enviar el código: $error');
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _errorMessage = adminAuthErrorMessage(
          error,
          fallback: 'No se pudo enviar el código. Inténtalo nuevamente.',
        );
      });
      return;
    }

    if (mounted) Navigator.of(context).pop(email);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Recuperar contraseña',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Te enviaremos un código de $adminRecoveryCodeLength dígitos '
                  'para definir una contraseña nueva.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                if (_errorMessage != null) ...[
                  AdminAuthBanner(message: _errorMessage!),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _emailController,
                  autofocus: true,
                  enabled: !_isSending,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  inputFormatters: [LengthLimitingTextInputFormatter(254)],
                  validator: validateAdminEmail,
                  onFieldSubmitted: (_) => _send(),
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
                  decoration: adminAuthInputDecoration(
                    label: 'Correo electrónico',
                    icon: Icons.alternate_email_rounded,
                  ),
                ),
                const SizedBox(height: 20),
                AdminAuthButton(
                  label: 'Enviar código',
                  loadingLabel: 'Enviando…',
                  isLoading: _isSending,
                  onPressed: _send,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isSending
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminRecoveryCodeScreen extends StatefulWidget {
  final String email;

  const AdminRecoveryCodeScreen({super.key, required this.email});

  @override
  State<AdminRecoveryCodeScreen> createState() =>
      _AdminRecoveryCodeScreenState();
}

class _AdminRecoveryCodeScreenState extends State<AdminRecoveryCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  Timer? _cooldownTimer;
  int _secondsRemaining = adminRecoveryResendSeconds;
  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    _secondsRemaining = adminRecoveryResendSeconds;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _secondsRemaining--);
      if (_secondsRemaining <= 0) timer.cancel();
    });
  }

  String get _formattedCooldown {
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _clearMessages() {
    if (_errorMessage != null || _notice != null) {
      setState(() {
        _errorMessage = null;
        _notice = null;
      });
    }
  }

  Future<void> _verify() async {
    if (_isVerifying || _isResending) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
      _notice = null;
    });

    try {
      final response = await Supabase.instance.client.auth
          .verifyOTP(
            type: OtpType.recovery,
            email: widget.email,
            token: _codeController.text.trim(),
          )
          .timeout(adminAuthTimeout);

      if (response.session == null) {
        if (!mounted) return;
        setState(() {
          _isVerifying = false;
          _errorMessage = 'El código es inválido o venció. Solicita uno nuevo.';
        });
        return;
      }
    } catch (error) {
      debugPrint('[AdminLogin] Error al verificar el código: $error');
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _errorMessage = adminAuthErrorMessage(
          error,
          fallback: 'No se pudo verificar el código. Inténtalo nuevamente.',
        );
      });
      return;
    }

    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AdminNewPasswordScreen()),
      ),
    );
  }

  Future<void> _resend() async {
    if (_isVerifying || _isResending || _secondsRemaining > 0) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _notice = null;
    });

    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(widget.email)
          .timeout(adminAuthTimeout);
      if (!mounted) return;
      _codeController.clear();
      setState(() {
        _notice = 'Enviamos un nuevo código a ${widget.email}.';
        _startCooldown();
      });
    } catch (error) {
      debugPrint('[AdminLogin] Error al reenviar el código: $error');
      if (!mounted) return;
      setState(
        () => _errorMessage = adminAuthErrorMessage(
          error,
          fallback: 'No se pudo reenviar el código. Inténtalo nuevamente.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isVerifying || _isResending;
    final canResend = !busy && _secondsRemaining == 0;

    return AdminAuthCard(
      title: 'Ingresa el código',
      subtitle:
          'Si existe una cuenta con ${widget.email}, enviamos un código de '
          '$adminRecoveryCodeLength dígitos. Si no llega en unos minutos, '
          'revisa la carpeta de spam.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              AdminAuthBanner(message: _errorMessage!),
              const SizedBox(height: 16),
            ],
            if (_notice != null) ...[
              AdminAuthBanner(isError: false, message: _notice!),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _codeController,
              autofocus: true,
              enabled: !busy,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(adminRecoveryCodeLength),
              ],
              validator: validateAdminRecoveryCode,
              onChanged: (_) => _clearMessages(),
              onFieldSubmitted: (_) => _verify(),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 8,
              ),
              decoration: adminAuthInputDecoration(
                label: 'Código de recuperación',
                icon: Icons.pin_outlined,
              ),
            ),
            const SizedBox(height: 22),
            AdminAuthButton(
              label: 'Verificar código',
              loadingLabel: 'Verificando…',
              isLoading: _isVerifying,
              onPressed: _verify,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: canResend ? _resend : null,
              child: _isResending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _secondsRemaining > 0
                          ? 'Reenviar código en $_formattedCooldown'
                          : '¿No recibiste el código? Reenviar',
                    ),
            ),
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Cambiar correo'),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminNewPasswordScreen extends StatefulWidget {
  const AdminNewPasswordScreen({super.key});

  @override
  State<AdminNewPasswordScreen> createState() => _AdminNewPasswordScreenState();
}

class _AdminNewPasswordScreenState extends State<AdminNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSaving = false;
  bool _obscure = true;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(password: _passwordController.text))
          .timeout(adminAuthTimeout);
    } catch (error) {
      debugPrint('[AdminLogin] Error al cambiar la contraseña: $error');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = adminAuthErrorMessage(
          error,
          fallback:
              'No se pudo cambiar la contraseña. Solicita un código nuevo.',
        );
      });
      return;
    }
    await _returnToLogin('Contraseña actualizada. Inicia sesión con la nueva.');
  }

  Future<void> _cancel() async {
    setState(() => _isSaving = true);
    await _returnToLogin(null);
  }

  Future<void> _returnToLogin(String? notice) async {
    try {
      await Supabase.instance.client.auth.signOut().timeout(adminAuthTimeout);
    } catch (error) {
      debugPrint('[AdminLogin] Error al cerrar la recuperación: $error');
    }
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => AdminLoginScreen(notice: notice),
        ),
        (_) => false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminAuthCard(
      title: 'Nueva contraseña',
      subtitle: 'Usa al menos 8 caracteres, con letras y números.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              AdminAuthBanner(message: _errorMessage!),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _passwordController,
              enabled: !_isSaving,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              inputFormatters: [LengthLimitingTextInputFormatter(72)],
              validator: validateAdminNewPassword,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
              decoration: adminAuthInputDecoration(
                label: 'Nueva contraseña',
                icon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  tooltip: _obscure
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmController,
              enabled: !_isSaving,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              inputFormatters: [LengthLimitingTextInputFormatter(72)],
              validator: (value) => value == _passwordController.text
                  ? null
                  : 'Las contraseñas no coinciden',
              onFieldSubmitted: (_) => _save(),
              style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
              decoration: adminAuthInputDecoration(
                label: 'Confirmar contraseña',
                icon: Icons.lock_outline_rounded,
              ),
            ),
            const SizedBox(height: 22),
            AdminAuthButton(
              label: 'Guardar contraseña',
              loadingLabel: 'Guardando…',
              isLoading: _isSaving,
              onPressed: _save,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isSaving ? null : _cancel,
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
