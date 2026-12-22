import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/core/service_locator.dart';
import '/mobile/features/auth/presentation/widgets/auth_input.dart';
import '/mobile/features/auth/presentation/screens/otp_verification.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _authService = ServiceLocator.auth;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  Future<void> _handleRegister() async {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final email = _emailController.text.trim();
      final user = await _authService
          .signUp(
            email: email,
            password: _passwordController.text,
            username: _usernameController.text.trim(),
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _errorMessage = 'No se pudo crear la cuenta. Revisa tus datos e inténtalo nuevamente.';
        });
        return;
      }

      final verified = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => OtpVerificationScreen(email: email)),
      );

      if (!mounted) return;

      if (verified == true) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      debugPrint('RegisterScreen: error en registro: $error');
      if (mounted) {
        setState(() {
          _errorMessage = AuthErrorMessages.from(
            error,
            action: AuthAction.register,
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _isLoading ? null : () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close_rounded),
            onPressed: _isLoading
                ? null
                : () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    Container(
                      width: 64,
                      height: 64,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: context.palette.primarySoft,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.pets_rounded,
                        color: context.palette.primary,
                        size: 34,
                      ),
                    ),
                    Text(
                      'Crea tu cuenta',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: AppTheme.cardDecoration(context),
                      child: Column(
                        children: [
                          AuthTextField(
                            controller: _usernameController,
                            label: 'Nombre de usuario',
                            prefixIcon: Icons.person_outline_rounded,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newUsername],
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !_isLoading,
                            maxLength: AuthLimits.username,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9_.]'),
                              ),
                            ],
                            onChanged: (_) => _clearError(),
                            validator: AuthValidators.username,
                          ),
                          const SizedBox(height: 14),
                          AuthTextField(
                            controller: _emailController,
                            label: 'Correo electrónico',
                            prefixIcon: Icons.alternate_email_rounded,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !_isLoading,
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
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !_isLoading,
                            maxLength: AuthLimits.password,
                            onChanged: (_) => _clearError(),
                            onToggleVisibility: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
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
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !_isLoading,
                            maxLength: AuthLimits.password,
                            onChanged: (_) => _clearError(),
                            onFieldSubmitted: (_) => _handleRegister(),
                            onToggleVisibility: () {
                              setState(
                                () => _obscureConfirmPassword =
                                    !_obscureConfirmPassword,
                              );
                            },
                            validator: (value) =>
                                AuthValidators.confirmPassword(
                                  value,
                                  _passwordController.text,
                                ),
                          ),
                          const SizedBox(height: 22),
                          AuthErrorBanner(
                            message: _errorMessage,
                            onDismiss: _clearError,
                          ),
                          AuthButton(
                            text: 'Crear cuenta',
                            isLoading: _isLoading,
                            onPressed: _handleRegister,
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
