import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/colors.dart';
import 'admin_dashboard_screen.dart';
import 'admin_password_recovery.dart';

class AdminLoginScreen extends StatefulWidget {
  /// Confirmación que se muestra al abrir la pantalla.
  final String? notice;

  const AdminLoginScreen({super.key, this.notice});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late bool _isRestoring;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  late String? _notice = widget.notice;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  @override
  void initState() {
    super.initState();
    _isRestoring = _auth.currentUser != null;
    _openInitialSession();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openInitialSession() async {
    if (await _isPasswordRecovery()) {
      if (!mounted) return;
      unawaited(
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const AdminNewPasswordScreen(),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;

    if (_auth.currentUser == null) {
      if (_hasUnusedAuthLink(Uri.base)) {
        setState(
          () => _errorMessage =
              'El enlace de recuperación venció, ya se usó o se abrió en otro '
              'navegador. Solicita uno nuevo.',
        );
      }
      return;
    }
    await _restoreAdminSession();
  }

  /// Indica si la sesión actual viene del correo de recuperación.
  ///
  /// Supabase procesa el enlace antes de mostrar esta pantalla y repite los
  /// eventos anteriores a cada suscriptor nuevo.
  Future<bool> _isPasswordRecovery() async {
    var isRecovery = false;
    final subscription = _auth.onAuthStateChange.listen((state) {
      switch (state.event) {
        case AuthChangeEvent.passwordRecovery:
          isRecovery = true;
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.signedOut:
          isRecovery = false;
        default:
          break;
      }
    }, onError: (Object _) {});
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    return isRecovery && _auth.currentSession != null;
  }

  /// Supabase limpia estos parámetros solo cuando el enlace funciona.
  bool _hasUnusedAuthLink(Uri uri) => const [
    'code',
    'error',
    'error_code',
  ].any(uri.queryParameters.containsKey);

  Future<Map<String, dynamic>?> _loadProfile(String userId) async {
    final profiles = Supabase.instance.client.from('profiles');
    try {
      return await profiles
          .select('role, is_active')
          .eq('id', userId)
          .maybeSingle();
    } on PostgrestException catch (error) {
      if (error.code != '42703') rethrow;
      return await profiles.select('role').eq('id', userId).maybeSingle();
    }
  }

  /// Abre el panel si la cuenta es de un administrador activo.
  ///
  /// En otro caso cierra la sesión y explica el motivo.
  Future<void> _enterIfAdmin(String userId) async {
    final profile = await _loadProfile(userId).timeout(adminAuthTimeout);
    final isActive = profile?['is_active'] != false;
    final isAdmin = profile?['role']?.toString() == 'admin';

    if (!isActive || !isAdmin) {
      await _auth.signOut();
      if (!mounted) return;
      setState(
        () => _errorMessage = !isActive
            ? 'Tu cuenta está deshabilitada. Contacta al administrador.'
            : 'Acceso denegado: tu cuenta no tiene permisos de administrador.',
      );
      return;
    }

    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const AdminDashboardScreen()),
      ),
    );
  }

  Future<void> _restoreAdminSession() async {
    try {
      await _enterIfAdmin(_auth.currentUser!.id);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage =
            'No se pudo validar tu sesión existente. Inicia sesión nuevamente.',
      );
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    setState(() {
      _errorMessage = null;
      _notice = null;
    });
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final response = await _auth
          .signInWithPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )
          .timeout(adminAuthTimeout);
      final user = response.user;
      if (response.session == null || user == null) {
        if (mounted) {
          setState(() => _errorMessage = 'No se pudo iniciar sesión.');
        }
        return;
      }
      await _enterIfAdmin(user.id);
    } on PostgrestException {
      if (mounted) {
        setState(
          () => _errorMessage =
              'No se pudieron validar los permisos de tu cuenta. Inténtalo '
              'nuevamente.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage = adminAuthErrorMessage(
            error,
            fallback: 'No se pudo iniciar sesión. Inténtalo nuevamente.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openForgotPassword() async {
    setState(() {
      _errorMessage = null;
      _notice = null;
    });
    await showDialog<void>(
      context: context,
      builder: (_) => AdminForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminAuthCard(
      title: 'Panel administrativo',
      subtitle: 'Ingresa con tu cuenta de administrador.',
      child: _isRestoring ? _buildRestoring() : _buildForm(),
    );
  }

  Widget _buildRestoring() {
    return Row(
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            'Validando tu sesión…',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              AdminAuthBanner(message: _errorMessage!),
              const SizedBox(height: 18),
            ] else if (_notice != null) ...[
              AdminAuthBanner(message: _notice!, isError: false),
              const SizedBox(height: 18),
            ],
            TextFormField(
              controller: _emailController,
              enabled: !_isLoading,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              validator: validateAdminEmail,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
              decoration: adminAuthInputDecoration(
                label: 'Correo electrónico',
                icon: Icons.alternate_email_rounded,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              enabled: !_isLoading,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.password],
              validator: (value) => value == null || value.isEmpty
                  ? 'Ingresa tu contraseña'
                  : null,
              onFieldSubmitted: (_) => _handleLogin(),
              style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
              decoration: adminAuthInputDecoration(
                label: 'Contraseña',
                icon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _openForgotPassword,
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
            ),
            const SizedBox(height: 14),
            AdminAuthButton(
              label: 'Iniciar sesión',
              loadingLabel: 'Validando acceso…',
              isLoading: _isLoading,
              onPressed: _handleLogin,
            ),
          ],
        ),
      ),
    );
  }
}
