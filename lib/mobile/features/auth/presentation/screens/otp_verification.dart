import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/core/service_locator.dart';
import '/mobile/features/auth/presentation/widgets/auth_input.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;

  const OtpVerificationScreen({super.key, required this.email});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const int _resendCooldownSeconds = 120;

  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _authService = ServiceLocator.auth;

  Timer? _cooldownTimer;
  int _secondsRemaining = _resendCooldownSeconds;
  bool _isLoading = false;
  bool _isResending = false;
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

  Future<void> _handleVerify() async {
    if (_isLoading || _isResending) return;

    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = await _authService
          .verifySignUpOtp(
            email: widget.email,
            token: _codeController.text.trim(),
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _errorMessage = 'No se pudo verificar el código. Intenta nuevamente.';
        });
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Cuenta verificada! Bienvenido a AnimalPedia.'),
          backgroundColor: context.palette.success,
        ),
      );

      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              e.message.toLowerCase().contains('expired') ||
                  e.message.toLowerCase().contains('invalid')
              ? 'El código es inválido o ha expirado. Solicita uno nuevo.'
              : e.message;
        });
      }
    } catch (error) {
      debugPrint('OtpVerificationScreen: error al verificar OTP: $error');
      if (mounted) {
        setState(() {
          _errorMessage = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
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
          .resendSignUpOtp(widget.email)
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Se ha enviado un nuevo código a tu correo.'),
          backgroundColor: context.palette.success,
        ),
      );
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (error) {
      debugPrint('OtpVerificationScreen: error al reenviar OTP: $error');
      if (mounted) {
        setState(() {
          _errorMessage =
              'No se pudo reenviar el código. Inténtalo en unos segundos.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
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
              child: Form(
                key: _formKey,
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
                        Icons.mark_email_read_outlined,
                        color: context.palette.primary,
                        size: 36,
                      ),
                    ),
                    Text(
                      'Verifica tu correo',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enviamos un código de 6 dígitos a\n${widget.email}',
                      style: AppTheme.bodyStyle(context),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: AppTheme.cardDecoration(context),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthTextField(
                            controller: _codeController,
                            label: 'Código de verificación',
                            prefixIcon: Icons.pin_outlined,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            enabled: !busy,
                            maxLength: 6,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onChanged: (_) => _clearError(),
                            onFieldSubmitted: (_) => _handleVerify(),
                            validator: (value) {
                              final code = value?.trim() ?? '';
                              if (code.isEmpty) {
                                return 'Ingresa el código enviado a tu correo.';
                              }
                              if (code.length != 6) {
                                return 'El código debe tener 6 dígitos.';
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
                            text: 'Verificar cuenta',
                            isLoading: _isLoading,
                            onPressed: busy ? null : _handleVerify,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: canResend ? _handleResendCode : null,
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
