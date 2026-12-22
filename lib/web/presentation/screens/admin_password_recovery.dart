import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/colors.dart';
import 'admin_login_screen.dart';

const Duration adminAuthTimeout = Duration(seconds: 20);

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

/// Mismas reglas que usa la app móvil para una contraseña nueva.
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

/// Traduce un error de Supabase Auth a un mensaje para el administrador.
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
  if (error.statusCode == '429') {
    return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
  }
  if (error is AuthRetryableFetchException) {
    return 'No se pudo contactar al servidor. Revisa tu conexión e inténtalo '
        'nuevamente.';
  }
  return fallback;
}

/// Dirección del panel a la que vuelve el enlace del correo.
///
/// Si no está autorizada en Supabase, el servicio usa la Site URL del proyecto
/// y el envío no falla.
String? adminRecoveryRedirectUrl(Uri base) {
  if (!base.isScheme('http') && !base.isScheme('https')) return null;
  return '${base.origin}${base.path}';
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

/// Fondo y card centrada que comparten las pantallas de acceso.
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
    // Vincula la pantalla al tema para repintarla si cambia el modo.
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

/// Mensaje de error o confirmación, visible para lectores de pantalla.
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

/// Botón principal con estado de carga.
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

/// Pide el correo y envía el enlace para restablecer la contraseña.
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
  String? _sentTo;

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
          .resetPasswordForEmail(
            email,
            redirectTo: adminRecoveryRedirectUrl(Uri.base),
          )
          .timeout(adminAuthTimeout);
      if (mounted) setState(() => _sentTo = email);
    } catch (error) {
      debugPrint('[AdminLogin] Error al enviar recuperación: $error');
      if (!mounted) return;
      setState(
        () => _errorMessage = adminAuthErrorMessage(
          error,
          fallback: 'No se pudo enviar el correo. Inténtalo nuevamente.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        sentTo == null ? 'Recuperar contraseña' : 'Revisa tu correo',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: sentTo == null ? _buildForm() : _buildConfirmation(sentTo),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Te enviaremos un enlace para definir una contraseña nueva.',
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
            label: 'Enviar enlace',
            loadingLabel: 'Enviando…',
            isLoading: _isSending,
            onPressed: _send,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _isSending ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmation(String email) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminAuthBanner(
          isError: false,
          message:
              'Si existe una cuenta con $email, recibirás un enlace para '
              'definir una contraseña nueva.',
        ),
        const SizedBox(height: 16),
        Text(
          'Ábrelo en este mismo navegador. Si no llega en unos minutos, '
          'revisa la carpeta de spam.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        AdminAuthButton(
          label: 'Volver al inicio de sesión',
          loadingLabel: '',
          isLoading: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Define la contraseña nueva al volver desde el enlace del correo.
///
/// Al terminar cierra la sesión de recuperación, para que el acceso al panel
/// siga pasando por la validación de rol del login.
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
              'No se pudo cambiar la contraseña. Solicita un enlace nuevo.',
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
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AdminLoginScreen(notice: notice),
        ),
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
