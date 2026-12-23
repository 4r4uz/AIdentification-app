import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/core/service_locator.dart';
import '/mobile/features/auth/presentation/widgets/auth_input.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String email;

  const ResetPasswordScreen({super.key, required this.email});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const int _resendCooldownSeconds = 120;

  final _otpFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = ServiceLocator.auth;

  Timer? _cooldownTimer;
  int _secondsRemaining = _resendCooldownSeconds;
  bool _isCodeVerified = false;
  bool _isLoading = false;
  bool _isResending = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _secondsRemaining = _resendCooldownSeconds);

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  String get _formattedCooldown {
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _clearError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  Future<void> _handleVerifyCode() async {
    if (_isLoading || _isResending) return;

    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_otpFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _authService
          .verifyRecoveryOtp(
            email: widget.email,
            token: _codeController.text.trim(),
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      _cooldownTimer?.cancel();
      setState(() => _isCodeVerified = true);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              e.message.toLowerCase().contains('expired') ||
                  e.message.toLowerCase().contains('invalid')
              ? 'El código es inválido o ha expirado.'
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'No se pudo verificar el código.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleResendCode() async {
    if (_isLoading || _isResending || _secondsRemaining > 0) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _isResending = true;
    });

    try {
      await _authService
          .resetPassword(widget.email)
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Nuevo código de recuperación enviado.'),
          backgroundColor: context.palette.success,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'No se pudo reenviar el código.');
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  Future<void> _handleUpdatePassword() async {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_passwordFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _authService
          .updatePassword(_newPasswordController.text)
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Contraseña actualizada correctamente.'),
          backgroundColor: context.palette.success,
        ),
      );

      // Como verifyOTP ya inició sesión, cerramos y entramos directo a la app
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Error al guardar la nueva contraseña.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading || _isResending;
    final canResend = !busy && _secondsRemaining == 0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Container(
                    width: 68,
                    height: 68,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: context.palette.primarySoft,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      _isCodeVerified
                          ? Icons.lock_reset_rounded
                          : Icons.mark_email_read_outlined,
                      color: context.palette.primary,
                      size: 36,
                    ),
                  ),
                  Text(
                    _isCodeVerified
                        ? 'Nueva contraseña'
                        : 'Recuperar contraseña',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isCodeVerified
                        ? 'Crea una contraseña segura para tu cuenta.'
                        : 'Enviamos un código de 6 dígitos a\n${widget.email}',
                    style: AppTheme.bodyStyle(context),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: AppTheme.cardDecoration(context),
                    child: !_isCodeVerified
                        ? Form(
                            key: _otpFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AuthTextField(
                                  controller: _codeController,
                                  label: 'Código de recuperación',
                                  prefixIcon: Icons.pin_outlined,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  enabled: !busy,
                                  maxLength: 6,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  onChanged: (_) => _clearError(),
                                  onFieldSubmitted: (_) => _handleVerifyCode(),
                                  validator: (value) {
                                    final code = value?.trim() ?? '';
                                    if (code.length != 6) {
                                      return 'Ingresa los 6 dígitos enviados a tu correo.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),
                                AuthErrorBanner(
                                  message: _errorMessage,
                                  onDismiss: _clearError,
                                ),
                                AuthButton(
                                  text: 'Verificar código',
                                  isLoading: _isLoading,
                                  onPressed: busy ? null : _handleVerifyCode,
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: canResend
                                      ? _handleResendCode
                                      : null,
                                  child: _isResending
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          _secondsRemaining > 0
                                              ? 'Reenviar código en $_formattedCooldown'
                                              : '¿No recibiste el código? Reenviar',
                                        ),
                                ),
                              ],
                            ),
                          )
                        : Form(
                            key: _passwordFormKey,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AuthTextField(
                                  controller: _newPasswordController,
                                  label: 'Nueva contraseña',
                                  prefixIcon: Icons.lock_outline_rounded,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  enabled: !_isLoading,
                                  maxLength: AuthLimits.password,
                                  onChanged: (value) => _clearError(),
                                  onToggleVisibility: () {
                                    setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    );
                                  },
                                  validator: AuthValidators.newPassword,
                                ),
                                const SizedBox(height: 14),
                                AuthTextField(
                                  controller: _confirmPasswordController,
                                  label: 'Confirmar contraseña',
                                  prefixIcon: Icons.lock_outline_rounded,
                                  obscureText: _obscureConfirmPassword,
                                  textInputAction: TextInputAction.done,
                                  enabled: !_isLoading,
                                  maxLength: AuthLimits.password,
                                  onChanged: (value) => _clearError(),
                                  onFieldSubmitted: (value) =>
                                      _handleUpdatePassword(),
                                  onToggleVisibility: () {
                                    setState(
                                      () => _obscureConfirmPassword =
                                          !_obscureConfirmPassword,
                                    );
                                  },
                                  validator: (value) =>
                                      AuthValidators.confirmPassword(
                                        value,
                                        _newPasswordController.text,
                                      ),
                                ),
                                const SizedBox(height: 20),
                                AuthErrorBanner(
                                  message: _errorMessage,
                                  onDismiss: _clearError,
                                ),
                                AuthButton(
                                  text: 'Guardar nueva contraseña',
                                  isLoading: _isLoading,
                                  onPressed: _handleUpdatePassword,
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
