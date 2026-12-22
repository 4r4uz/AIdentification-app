import 'package:aidentification_app/mobile/features/auth/presentation/screens/reset_password.dart';
import 'package:material_ui/material_ui.dart';

import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/core/service_locator.dart';
import '/mobile/features/auth/presentation/widgets/auth_input.dart';

import 'package:flutter/services.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = ServiceLocator.auth;
  bool _isLoading = false;
  bool _isResetting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  Future<void> _handleLogin() async {
    if (_isLoading || _isResetting) return;

    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = await _authService
          .signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _errorMessage = 'No se pudo iniciar sesión. Verifica tus datos e inténtalo nuevamente.';
        });
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Inicio de sesión exitoso'),
          backgroundColor: context.palette.success,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('LoginScreen: error en inicio de sesión: $error');
      if (mounted) {
        setState(() {
          _errorMessage = AuthErrorMessages.from(
            error,
            action: AuthAction.login,
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleResetPassword() async {
    if (_isLoading || _isResetting) return;

    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _errorMessage =
            'Ingresa tu correo electrónico para recuperar la contraseña.';
      });
      return;
    }

    final emailError = AuthValidators.email(email);
    if (emailError != null) {
      setState(() => _errorMessage = emailError);
      return;
    }

    setState(() {
      _errorMessage = null;
      _isResetting = true;
    });

    try {
      await _authService
          .resetPassword(email)
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      setState(() => _isResetting = false);

      final updated = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => ResetPasswordScreen(email: email)),
      );

      if (updated == true && mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      debugPrint('LoginScreen: error al recuperar contraseña: $error');
      if (mounted) {
        setState(() {
          _errorMessage = AuthErrorMessages.from(
            error,
            action: AuthAction.resetPassword,
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isResetting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading || _isResetting;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: 72,
                      height: 72,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: context.palette.primarySoft,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Icon(
                        Icons.pets_rounded,
                        color: context.palette.primary,
                        size: 38,
                      ),
                    ),
                    Text(
                      'AnimalPedia',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: AppTheme.cardDecoration(context),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Bienvenido de nuevo',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Inicia sesión para continuar explorando.',
                            style: AppTheme.bodyStyle(context),
                          ),
                          const SizedBox(height: 24),
                          AuthTextField(
                            controller: _emailController,
                            label: 'Correo electrónico',
                            prefixIcon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !busy,
                            maxLength: AuthLimits.email,
                            inputFormatters: [
                              FilteringTextInputFormatter.deny(RegExp(r'\s')),
                            ],
                            onChanged: (_) => _clearError(),
                            validator: AuthValidators.email,
                          ),
                          const SizedBox(height: 14),
                          AuthTextField(
                            controller: _passwordController,
                            label: 'Contraseña',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !busy,
                            maxLength: AuthLimits.password,
                            onChanged: (_) => _clearError(),
                            onFieldSubmitted: (_) => _handleLogin(),
                            onToggleVisibility: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                            validator: AuthValidators.loginPassword,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: busy ? null : _handleResetPassword,
                              child: _isResetting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('¿Olvidaste tu contraseña?'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          AuthErrorBanner(
                            message: _errorMessage,
                            onDismiss: _clearError,
                          ),
                          AuthButton(
                            text: 'Iniciar sesión',
                            isLoading: _isLoading,
                            onPressed: busy ? null : _handleLogin,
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
