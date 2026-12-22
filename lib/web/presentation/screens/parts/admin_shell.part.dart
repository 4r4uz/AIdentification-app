part of '../admin_dashboard_screen.dart';

class _Sidebar extends StatelessWidget {
  final AdminTab selectedTab;
  final ValueChanged<AdminTab> onSelectTab;

  const _Sidebar({required this.selectedTab, required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      color: AppColors.navBackground,
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildLogo(),
            const SizedBox(height: 18),
            _SidebarNavItem(
              icon: Icons.dashboard_outlined,
              label: 'Resumen',
              isSelected: selectedTab == AdminTab.dashboard,
              onTap: () => onSelectTab(AdminTab.dashboard),
            ),
            _SidebarNavItem(
              icon: Icons.travel_explore_outlined,
              label: 'Avistamientos',
              isSelected: selectedTab == AdminTab.detections,
              onTap: () => onSelectTab(AdminTab.detections),
            ),
            _SidebarNavItem(
              icon: Icons.map_outlined,
              label: 'Mapa',
              isSelected: selectedTab == AdminTab.map,
              onTap: () => onSelectTab(AdminTab.map),
            ),
            _SidebarNavItem(
              icon: Icons.biotech_outlined,
              label: 'Análisis IA',
              isSelected: selectedTab == AdminTab.animalAnalysis,
              onTap: () => onSelectTab(AdminTab.animalAnalysis),
            ),
            _SidebarNavItem(
              icon: Icons.pets_outlined,
              label: 'Especies',
              isSelected: selectedTab == AdminTab.species,
              onTap: () => onSelectTab(AdminTab.species),
            ),
            _SidebarNavItem(
              icon: Icons.military_tech_outlined,
              label: 'Gamificación',
              isSelected: selectedTab == AdminTab.gamification,
              onTap: () => onSelectTab(AdminTab.gamification),
            ),
            _SidebarNavItem(
              icon: Icons.people_outline,
              label: 'Usuarios',
              isSelected: selectedTab == AdminTab.users,
              onTap: () => onSelectTab(AdminTab.users),
            ),
            _SidebarNavItem(
              icon: Icons.receipt_long_outlined,
              label: 'Suscripciones',
              isSelected: selectedTab == AdminTab.subscriptions,
              onTap: () => onSelectTab(AdminTab.subscriptions),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 22, 18, 4),
      child: _PanelBrand(color: Colors.white, detailColor: Colors.white70),
    );
  }
}

/// Logo de la app con el nombre del panel.
class _PanelBrand extends StatelessWidget {
  final Color color;
  final Color detailColor;

  const _PanelBrand({required this.color, required this.detailColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _PanelLogo(size: 42),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AnimalPedia',
              style: TextStyle(
                color: color,
                fontSize: 18,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Panel administrativo',
              style: TextStyle(color: detailColor, fontSize: 12, height: 1.3),
            ),
          ],
        ),
      ],
    );
  }
}

class _PanelLogo extends StatelessWidget {
  final double size;

  const _PanelLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: Image.asset(
        'assets/icons/app_icon.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: isSelected
            ? Colors.white.withValues(alpha: 0.13)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: isSelected ? AppColors.primaryLight : Colors.white60,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopNavigation extends StatelessWidget {
  final AdminTab selectedTab;
  final ValueChanged<AdminTab> onSelectTab;

  const _DesktopNavigation({
    required this.selectedTab,
    required this.onSelectTab,
  });

  static const _items = <(IconData, String, AdminTab)>[
    (Icons.dashboard_outlined, 'Resumen', AdminTab.dashboard),
    (Icons.travel_explore_outlined, 'Avistamientos', AdminTab.detections),
    (Icons.map_outlined, 'Mapa', AdminTab.map),
    (Icons.biotech_outlined, 'Análisis IA', AdminTab.animalAnalysis),
    (Icons.pets_outlined, 'Especies', AdminTab.species),
    (Icons.military_tech_outlined, 'Gamificación', AdminTab.gamification),
    (Icons.people_outline, 'Usuarios', AdminTab.users),
    (Icons.receipt_long_outlined, 'Suscripciones', AdminTab.subscriptions),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.fromLTRB(30, 0, 30, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _items.map((item) {
            final selected = selectedTab == item.$3;
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: InkWell(
                onTap: () => onSelectTab(item.$3),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primaryLight : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.$1,
                        size: 18,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        item.$2,
                        style: TextStyle(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final String? accountName;
  final String? accountEmail;
  final String? avatarUrl;
  final VoidCallback onAccount;
  final VoidCallback onLogout;
  final bool showMenu;
  final bool serviceHealthy;
  final bool checkingService;
  final Duration? serviceLatency;
  final VoidCallback onRefreshService;

  const _TopBar({
    required this.title,
    required this.accountName,
    required this.accountEmail,
    required this.avatarUrl,
    required this.onAccount,
    required this.onLogout,
    required this.showMenu,
    required this.serviceHealthy,
    required this.checkingService,
    required this.serviceLatency,
    required this.onRefreshService,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: EdgeInsets.symmetric(horizontal: showMenu ? 12 : 30),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: showMenu
            ? Border(bottom: BorderSide(color: AppColors.divider))
            : null,
      ),
      child: Row(
        children: [
          if (showMenu) ...[
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Abrir navegación',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              ),
            ),
            const SizedBox(width: 4),
            const _PanelLogo(size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ] else ...[
            _PanelBrand(
              color: AppColors.textPrimary,
              detailColor: AppColors.textSecondary,
            ),
            const Spacer(),
          ],
          const SizedBox(width: 12),
          if (!showMenu)
            Tooltip(
              message: checkingService
                  ? 'Comprobando servicio'
                  : serviceHealthy
                  ? 'Servicio operativo${serviceLatency == null ? '' : ' · ${serviceLatency!.inMilliseconds} ms'}'
                  : 'Servicio no disponible',
              child: InkWell(
                onTap: checkingService ? null : onRefreshService,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (checkingService)
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: serviceHealthy
                                ? AppColors.success
                                : AppColors.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        checkingService
                            ? 'Comprobando'
                            : serviceHealthy
                            ? 'Operativo'
                            : 'Sin conexión',
                        style: TextStyle(
                          color: serviceHealthy
                              ? AppColors.textPrimary
                              : AppColors.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(width: 10),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: WebThemeController.mode,
            builder: (context, themeMode, _) {
              final isDark = themeMode == ThemeMode.dark;
              return IconButton(
                style: IconButton.styleFrom(
                  fixedSize: const Size(44, 44),
                  side: BorderSide(color: AppColors.divider),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                tooltip: isDark ? 'Usar tema claro' : 'Usar tema oscuro',
                onPressed: WebThemeController.toggle,
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              );
            },
          ),
          const SizedBox(width: 10),
          PopupMenuButton<_AccountMenuAction>(
            tooltip: 'Cuenta',
            offset: const Offset(0, 8),
            position: PopupMenuPosition.under,
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppColors.divider),
            ),
            onSelected: (action) {
              switch (action) {
                case _AccountMenuAction.account:
                  onAccount();
                  break;
                case _AccountMenuAction.logout:
                  onLogout();
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accountName ?? 'Administrador',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (accountEmail != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        accountEmail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const PopupMenuDivider(height: 8),
              const PopupMenuItem(
                value: _AccountMenuAction.account,
                height: 42,
                child: Row(
                  children: [
                    Icon(Icons.person_outline, size: 18),
                    SizedBox(width: 10),
                    Text('Mi cuenta'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _AccountMenuAction.logout,
                height: 42,
                child: Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: AppColors.error,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Cerrar sesión',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ],
                ),
              ),
            ],
            child: Container(
              height: 44,
              padding: EdgeInsets.symmetric(horizontal: showMenu ? 6 : 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.divider),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  ProfileAvatar(
                    name: accountName,
                    avatarUrl: avatarUrl,
                    radius: 15,
                  ),
                  if (!showMenu) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        accountName ?? 'Administrador',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _AccountMenuAction { account, logout }

class _AccountPanel extends StatelessWidget {
  final String? name;
  final String? email;
  final String? avatarUrl;
  final String? role;
  final VoidCallback onClose;

  const _AccountPanel({
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.role,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
              child: Row(
                children: [
                  Text(
                    'Mi cuenta',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: onClose,
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: AppColors.divider, height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: ProfileAvatar(
                        name: name,
                        avatarUrl: avatarUrl,
                        radius: 36,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        name ?? 'Administrador',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (email != null) ...[
                      const SizedBox(height: 4),
                      Center(
                        child: Text(
                          email!,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    _AccountDetail(label: 'Cuenta', value: 'Administrador'),
                    const SizedBox(height: 10),
                    _AccountDetail(label: 'Rol', value: role ?? 'admin'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountDetail extends StatelessWidget {
  final String label;
  final String value;

  const _AccountDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
