import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/features/auth/data/services/auth_service.dart';
import '/mobile/features/auth/presentation/screens/login_screen.dart';
import '/mobile/features/auth/presentation/screens/register_screen.dart';
import '/mobile/features/home/presentation/screens/home_screen.dart';
import '/mobile/features/camera/presentation/screens/camera_screen.dart';
import '/mobile/features/map/presentation/screens/sightings_map_screen.dart';
import '/mobile/features/gallery/presentation/screens/gallery_screen.dart';
import '/mobile/features/gamification/presentation/widgets/achievement_widgets.dart';
import '/mobile/features/profile/data/services/profile_refresh_notifier.dart';
import '/mobile/features/profile/presentation/screens/profile_screen.dart';
import '/mobile/features/subscription/presentation/screens/subscription_screen.dart';
import '/mobile/core/theme/colors.dart';

/// Modelo de datos para items de navegación
class _NavItemData {
  final IconData icon;
  final String label;

  const _NavItemData({required this.icon, required this.label});
}

class BottomNavigation extends StatefulWidget {
  const BottomNavigation({super.key});

  @override
  State<BottomNavigation> createState() => _BottomNavigationState();
}

class _BottomNavigationState extends State<BottomNavigation> {
  int _currentIndex = 0;
  bool _hasVisitedCamera = false;
  final AuthService _authService = ServiceLocator.auth;
  late bool _isAuthenticated;
  late final StreamSubscription<AuthState> _authSubscription;

  static const List<_NavItemData> _navItems = [
    _NavItemData(icon: Icons.home, label: 'Inicio'),
    _NavItemData(icon: Icons.camera_alt, label: 'Identificar'),
    _NavItemData(icon: Icons.map_outlined, label: 'Mapa'),
    _NavItemData(icon: Icons.collections, label: 'Colección'),
    _NavItemData(icon: Icons.workspace_premium_outlined, label: 'Suscripción'),
  ];

  @override
  void initState() {
    super.initState();
    _isAuthenticated = _authService.isAuthenticated;
    _authSubscription = _authService.authStateChanges.listen((_) {
      if (mounted) {
        setState(() => _isAuthenticated = _authService.isAuthenticated);
      }
    });
    ProfileRefreshNotifier.detectionSaved.addListener(_onDetectionSaved);
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    ProfileRefreshNotifier.detectionSaved.removeListener(_onDetectionSaved);
    super.dispose();
  }

  void _onDetectionSaved() {
    if (mounted) unawaited(announceNewAchievements(context));
  }

  List<Widget> get _screens => [
    HomeScreen(onNavigate: _onItemTapped, onProfileTap: () => _openProfile()),
    _hasVisitedCamera
        ? CameraScreen(isActive: _currentIndex == 1)
        : const SizedBox.shrink(),
    SightingsMapScreen(
      key: ValueKey(_authService.currentUser?.id),
      isActive: _currentIndex == 2,
      isAuthenticated: _isAuthenticated,
      onLoginRequired: _openLogin,
      onRegisterRequired: _openRegister,
    ),
    GalleryScreen(
      key: ValueKey(_authService.currentUser?.id),
      isActive: _currentIndex == 3 && _isAuthenticated,
      isAuthenticated: _isAuthenticated,
      onLoginRequired: _openLogin,
      onRegisterRequired: _openRegister,
    ),
    const SubscriptionScreen(),
  ];

  Future<void> _openLogin() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const LoginScreen()),
    );
    if (result == true && mounted) {
      setState(() => _isAuthenticated = _authService.isAuthenticated);
    }
  }

  Future<void> _openRegister() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => const RegisterScreen()));
    if (mounted) {
      setState(() => _isAuthenticated = _authService.isAuthenticated);
    }
  }

  Future<void> _openProfile() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProfileScreen(isAuthenticated: _isAuthenticated),
      ),
    );

    if (result == true && mounted) {
      setState(() {
        _isAuthenticated = _authService.isAuthenticated;
      });
    }
  }

  void _onItemTapped(int index) {
    if (index != _currentIndex) {
      setState(() {
        _currentIndex = index;
        if (index == 1) _hasVisitedCamera = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onItemTapped,
        backgroundColor: context.palette.surface,
        indicatorColor: context.palette.primarySoft,
        elevation: 0,
        destinations: _navItems
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.icon, color: context.palette.primary),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
