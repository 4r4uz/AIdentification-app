import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/mobile/core/preferences/app_preferences.dart';
import '/mobile/core/service_locator.dart';
import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/core/theme/theme_controller.dart';
import '/mobile/features/auth/data/models/user_model.dart';
import '/mobile/features/auth/presentation/screens/login_screen.dart';
import '/mobile/features/auth/presentation/screens/register_screen.dart';
import '/mobile/core/theme/palettes.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _authService = ServiceLocator.auth;

  StreamSubscription<AuthState>? _authSubscription;

  bool _showEmail = false;
  bool _isSigningOut = false;
  bool _isUpdatingPhotoPreference = false;

  late Future<bool> _autoSavePhotos;
  late Future<UserModel?> _userProfile;

  @override
  void initState() {
    super.initState();

    _autoSavePhotos = AppPreferences.shouldAutoSaveIdentificationPhotos();
    _userProfile = _authService.getCurrentUserProfile();

    _authSubscription = _authService.authStateChanges.listen((_) {
      if (!mounted) return;

      setState(() {
        _showEmail = false;
        _userProfile = _authService.getCurrentUserProfile();
      });
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _refreshUserProfile() {
    setState(() {
      _userProfile = _authService.getCurrentUserProfile();
    });
  }

  Future<void> _openAuthScreen(Widget screen) async {
    final result = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => screen));

    if (result == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    try {
      await ThemeController.setMode(mode);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar el tema: $error'),
          backgroundColor: context.palette.error,
        ),
      );
    }
  }

  Future<void> _changePalette(AppPaletteOption option) async {
    try {
      await ThemeController.setPalette(option);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar la paleta: $error'),
          backgroundColor: context.palette.error,
        ),
      );
    }
  }

  Future<void> _openDeviceSettings() async {
    final opened = await openAppSettings();

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No se pudieron abrir los ajustes del dispositivo.',
          ),
          backgroundColor: context.palette.error,
        ),
      );
    }
  }

  Future<void> _setAutoSavePhotos(bool enabled) async {
    setState(() => _isUpdatingPhotoPreference = true);

    try {
      await AppPreferences.setAutoSaveIdentificationPhotos(enabled);

      if (mounted) {
        setState(() {
          _autoSavePhotos = Future.value(enabled);
        });
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar la preferencia: $error'),
          backgroundColor: context.palette.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPhotoPreference = false);
      }
    }
  }

  void _reloadAutoSavePhotos() {
    setState(() {
      _autoSavePhotos = AppPreferences.shouldAutoSaveIdentificationPhotos();
    });
  }

  void _showAppInfo() {
    showAboutDialog(
      context: context,
      applicationName: 'AnimalPedia',
      applicationVersion: '0.1.0',
      applicationLegalese: 'Explora y aprende sobre la fauna.',
    );
  }

  Future<void> _showChangeUsernameDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _AccountChangeDialog(
        type: _AccountChangeType.username,
        onSubmit: (values) async {
          await _authService.changeUsername(
            currentPassword: values.currentPassword,
            newUsername: values.newValue,
          );
        },
      ),
    );

    if (changed == true && mounted) {
      _refreshUserProfile();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nombre de usuario actualizado correctamente.'),
        ),
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _AccountChangeDialog(
        type: _AccountChangeType.password,
        onSubmit: (values) async {
          await _authService.changePassword(
            currentPassword: values.currentPassword,
            newPassword: values.newValue,
          );
        },
      ),
    );

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contraseña actualizada correctamente.')),
      );
    }
  }

  Future<void> _signOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres cerrar tu sesión de AnimalPedia?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Cerrar sesión',
              style: TextStyle(color: context.palette.error),
            ),
          ),
        ],
      ),
    );

    if (shouldSignOut != true || !mounted) return;

    setState(() => _isSigningOut = true);

    try {
      await _authService.signOut();

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo cerrar sesión: $error'),
            backgroundColor: context.palette.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración'),
        backgroundColor: context.palette.primarySoft,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.palette.primarySoft.withValues(alpha: 0.45),
              context.palette.background,
              context.palette.background,
            ],
            stops: const [0, 0.3, 1],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            _SettingsSection(
              icon: Icons.person_rounded,
              title: 'Cuenta',
              child: user == null
                  ? _GuestAccount(
                      onLogin: () => _openAuthScreen(const LoginScreen()),
                      onRegister: () => _openAuthScreen(const RegisterScreen()),
                    )
                  : Column(
                      children: [
                        FutureBuilder<UserModel?>(
                          future: _userProfile,
                          builder: (context, snapshot) {
                            final username =
                                snapshot.data?.username?.trim().isNotEmpty ==
                                    true
                                ? snapshot.data!.username!.trim()
                                : 'Explorador';

                            return _AccountCard(
                              user: user,
                              username: username,
                              showEmail: _showEmail,
                              onToggleEmail: () {
                                setState(() {
                                  _showEmail = !_showEmail;
                                });
                              },
                              isLoading:
                                  snapshot.connectionState ==
                                  ConnectionState.waiting,
                            );
                          },
                        ),
                        const Divider(height: 1),
                        _SettingsRow(
                          icon: Icons.person_outline_rounded,
                          title: 'Cambiar nombre de usuario',
                          subtitle: 'Modifica el nombre de tu perfil',
                          onTap: _showChangeUsernameDialog,
                        ),
                        const Divider(height: 1),
                        _SettingsRow(
                          icon: Icons.lock_outline_rounded,
                          title: 'Cambiar contraseña',
                          subtitle: 'Actualiza la contraseña de tu cuenta',
                          onTap: _showChangePasswordDialog,
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            _SettingsSection(
              icon: Icons.palette_rounded,
              title: 'Personalización',
              child: Column(
                children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.mode,
                    builder: (context, themeMode, _) => _ThemePreference(
                      selectedMode: themeMode,
                      onChanged: _changeTheme,
                    ),
                  ),
                  ValueListenableBuilder<AppPaletteOption>(
                    valueListenable: ThemeController.palette,
                    builder: (context, option, _) => _PalettePicker(
                      selected: option,
                      onChanged: _changePalette,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SettingsSection(
              icon: Icons.shield_rounded,
              title: 'Privacidad y seguridad',
              child: Column(
                children: [
                  _SettingsRow(
                    icon: Icons.lock_rounded,
                    title: 'Permisos',
                    subtitle: 'Gestiona los permisos de la aplicación',
                    onTap: _openDeviceSettings,
                  ),
                  const Divider(height: 1),
                  FutureBuilder<bool>(
                    future: _autoSavePhotos,
                    builder: (context, snapshot) {
                      final isLoading =
                          snapshot.connectionState == ConnectionState.waiting;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        leading: Icon(
                          Icons.save_alt_rounded,
                          color: context.palette.primary,
                          size: 25,
                        ),
                        title: const Text(
                          'Guardar fotos automáticamente',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          snapshot.hasError
                              ? 'No se pudo cargar la preferencia.'
                              : 'Guarda cada identificación en tu galería.',
                          style: AppTheme.bodyStyle(context),
                        ),
                        trailing: snapshot.hasError
                            ? IconButton(
                                tooltip: 'Reintentar',
                                onPressed: _reloadAutoSavePhotos,
                                icon: const Icon(Icons.refresh_rounded),
                              )
                            : isLoading || _isUpdatingPhotoPreference
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Switch(
                                value: snapshot.data ?? false,
                                onChanged: snapshot.hasData
                                    ? _setAutoSavePhotos
                                    : null,
                              ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: TextButton(
                onPressed: _showAppInfo,
                child: const Text('Acerca de AnimalPedia'),
              ),
            ),
            if (user != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: _isSigningOut ? null : _signOut,
                  icon: _isSigningOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout_rounded),
                  label: Text(
                    _isSigningOut ? 'Cerrando sesión...' : 'Cerrar sesión',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.palette.error,
                    side: BorderSide(
                      color: context.palette.error.withValues(alpha: 0.35),
                    ),
                    backgroundColor: context.palette.surface.withValues(
                      alpha: 0.8,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SettingsSection({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Row(
            children: [
              Icon(icon, size: 23, color: palette.primary),
              const SizedBox(width: 9),
              Text(
                title,
                style: AppTheme.headingStyle(context)
                    .copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: palette.surface.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.border),
            boxShadow: [
              BoxShadow(
                color: palette.textPrimary.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      leading: Icon(icon, color: palette.primary, size: 25),
      title: Text(
        title,
        style: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: AppTheme.bodyStyle(context)),
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right_rounded, color: palette.primary),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final User user;
  final String username;
  final bool showEmail;
  final bool isLoading;
  final VoidCallback onToggleEmail;

  const _AccountCard({
    required this.user,
    required this.username,
    required this.showEmail,
    required this.onToggleEmail,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: palette.primarySoft,
            foregroundColor: palette.primary,
            child: const Icon(Icons.person_rounded, size: 34),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isLoading ? 'Cargando...' : username,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  showEmail ? (user.email ?? 'Sin correo') : 'Correo oculto',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(context),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: showEmail ? 'Ocultar correo' : 'Mostrar correo',
            onPressed: onToggleEmail,
            icon: Icon(
              showEmail
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: palette.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestAccount extends StatelessWidget {
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  const _GuestAccount({required this.onLogin, required this.onRegister});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Inicia sesión para sincronizar tus hallazgos y guardar tus fotos.',
            style: AppTheme.bodyStyle(context),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onLogin,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Iniciar sesión'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRegister,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Crear cuenta'),
          ),
        ],
      ),
    );
  }
}

class _ThemePreference extends StatelessWidget {
  final ThemeMode selectedMode;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemePreference({required this.selectedMode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tema de la aplicación',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Claro, oscuro o según el dispositivo',
            style: AppTheme.bodyStyle(context),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_rounded),
                  label: Text('Claro'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_rounded),
                  label: Text('Oscuro'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.settings_brightness_rounded),
                  label: Text('Sistema'),
                ),
              ],
              selected: {selectedMode},
              onSelectionChanged: (selection) => onChanged(selection.first),
            ),
          ),
        ],
      ),
    );
  }
}

class _PalettePicker extends StatelessWidget {
  final AppPaletteOption selected;
  final ValueChanged<AppPaletteOption> onChanged;

  const _PalettePicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Paleta de colores',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Elige la identidad visual de la app',
            style: AppTheme.bodyStyle(context),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final option in AppPaletteOption.all)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _PaletteTile(
                      preview: isDark ? option.dark : option.light,
                      name: option.name,
                      selected: option.id == selected.id,
                      onTap: () => onChanged(option),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaletteTile extends StatelessWidget {
  final AppPalette preview;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteTile({
    required this.preview,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget dot(Color color) => Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: preview.border),
      ),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: preview.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? preview.primary : preview.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [dot(preview.primary), dot(preview.primarySoft)],
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: TextStyle(
                color: preview.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _AccountChangeType { username, password }

class _AccountChangeValues {
  final String currentPassword;
  final String newValue;

  const _AccountChangeValues({
    required this.currentPassword,
    required this.newValue,
  });
}

class _AccountChangeDialog extends StatefulWidget {
  final _AccountChangeType type;
  final Future<void> Function(_AccountChangeValues values) onSubmit;

  const _AccountChangeDialog({required this.type, required this.onSubmit});

  @override
  State<_AccountChangeDialog> createState() => _AccountChangeDialogState();
}

class _AccountChangeDialogState extends State<_AccountChangeDialog> {
  final _formKey = GlobalKey<FormState>();

  final _currentPasswordController = TextEditingController();
  final _newValueController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  bool _isLoading = false;
  String? _errorMessage;

  bool get _isUsername => widget.type == _AccountChangeType.username;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newValueController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Ingresa tu contraseña actual.';
    }

    if (value.length > 72) {
      return 'La contraseña supera el límite permitido.';
    }

    return null;
  }

  String? _validateNewValue(String? value) {
    final text = value ?? '';

    if (text.isEmpty) {
      return _isUsername
          ? 'Ingresa un nombre de usuario.'
          : 'Ingresa una nueva contraseña.';
    }

    if (_isUsername) {
      if (text.trim().length < 3) {
        return 'Debe contener al menos 3 caracteres.';
      }

      if (text.trim().length > 20) {
        return 'Máximo 20 caracteres.';
      }

      if (!RegExp(r'^[A-Za-z0-9_.]+$').hasMatch(text.trim())) {
        return 'Solo letras, números, "_" y ".".';
      }

      return null;
    }

    if (text.length < 8) {
      return 'Debe tener al menos 8 caracteres.';
    }

    if (text.length > 72) {
      return 'Máximo 72 caracteres.';
    }

    if (!RegExp(r'[A-Za-z]').hasMatch(text) || !RegExp(r'\d').hasMatch(text)) {
      return 'Incluye al menos una letra y un número.';
    }

    if (text == _currentPasswordController.text) {
      return 'La nueva contraseña debe ser diferente.';
    }

    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu nueva contraseña.';
    }

    if (value != _newValueController.text) {
      return 'Las contraseñas no coinciden.';
    }

    return null;
  }

  String _getErrorMessage(Object error) {
    if (error is AuthException) {
      final code = error.code?.toLowerCase();
      final message = error.message.toLowerCase();

      if (code == 'invalid_credentials' ||
          message.contains('invalid login credentials') ||
          message.contains('invalid credentials')) {
        return 'La contraseña actual es incorrecta.';
      }

      if (code == 'weak_password' ||
          message.contains('weak password') ||
          message.contains('password should be')) {
        return 'La nueva contraseña no cumple los requisitos.';
      }

      if (code == 'over_request_rate_limit' ||
          code == 'over_email_send_rate_limit') {
        return 'Demasiados intentos. Espera unos minutos.';
      }

      return 'No se pudo completar la operación. Inténtalo nuevamente.';
    }

    if (error is PostgrestException) {
      if (error.code == '23505') {
        return 'Ese nombre de usuario ya está en uso.';
      }

      if (error.code == '42501' || error.code == '401') {
        return 'No tienes permiso para modificar este perfil.';
      }

      return 'No se pudo actualizar el perfil. Inténtalo nuevamente.';
    }

    return 'Ocurrió un error. Comprueba tus datos e inténtalo nuevamente.';
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await widget.onSubmit(
        _AccountChangeValues(
          currentPassword: _currentPasswordController.text,
          newValue: _newValueController.text.trim(),
        ),
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = _getErrorMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggle,
    String? Function(String?)? validator,
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      enabled: !_isLoading,
      validator: validator,
      maxLength: 72,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: textInputAction,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: obscureText ? 'Mostrar contraseña' : 'Ocultar contraseña',
          onPressed: onToggle,
          icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility),
        ),
        counterText: '',
        errorMaxLines: 2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AlertDialog(
      title: Text(
        _isUsername ? 'Cambiar nombre de usuario' : 'Cambiar contraseña',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isUsername
                    ? 'Ingresa tu nuevo nombre de usuario y confirma tu contraseña actual.'
                    : 'Confirma tu contraseña actual e ingresa una nueva.',
                style: AppTheme.bodyStyle(context),
              ),
              const SizedBox(height: 20),

              // Nombre nuevo o contraseña nueva.
              if (_isUsername)
                TextFormField(
                  controller: _newValueController,
                  enabled: !_isLoading,
                  validator: _validateNewValue,
                  maxLength: 20,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Nuevo nombre de usuario',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    counterText: '',
                    errorMaxLines: 2,
                  ),
                )
              else ...[
                _passwordField(
                  controller: _newValueController,
                  label: 'Nueva contraseña',
                  obscureText: _obscureNewPassword,
                  onToggle: () {
                    setState(() {
                      _obscureNewPassword = !_obscureNewPassword;
                    });
                  },
                  validator: _validateNewValue,
                ),
                const SizedBox(height: 16),
                _passwordField(
                  controller: _confirmPasswordController,
                  label: 'Confirmar nueva contraseña',
                  obscureText: _obscureConfirmPassword,
                  onToggle: () {
                    setState(() {
                      _obscureConfirmPassword = !_obscureConfirmPassword;
                    });
                  },
                  validator: _validateConfirmation,
                  textInputAction: TextInputAction.next,
                ),
              ],

              const SizedBox(height: 16),

              _passwordField(
                controller: _currentPasswordController,
                label: 'Contraseña actual',
                obscureText: _obscureCurrentPassword,
                onToggle: () {
                  setState(() {
                    _obscureCurrentPassword = !_obscureCurrentPassword;
                  });
                },
                validator: _validateCurrentPassword,
                textInputAction: TextInputAction.done,
              ),

              if (_isUsername) ...[
                const SizedBox(height: 10),
                Text(
                  'Entre 3 y 20 caracteres. Solo letras, números, '
                  'guion bajo (_) y punto (.).',
                  style: AppTheme.bodyStyle(context)
                      .copyWith(fontSize: 12, color: palette.textSecondary),
                ),
              ] else ...[
                const SizedBox(height: 10),
                Text(
                  'Mínimo 8 caracteres, incluyendo una letra y un número.',
                  style: AppTheme.bodyStyle(context)
                      .copyWith(fontSize: 12, color: palette.textSecondary),
                ),
              ],

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: palette.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: palette.error,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: palette.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _submit,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isUsername ? 'Guardar cambios' : 'Cambiar contraseña'),
        ),
      ],
    );
  }
}
