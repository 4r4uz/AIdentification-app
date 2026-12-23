part of '../admin_dashboard_screen.dart';

enum _UserStatusFilter { all, active, inactive }

enum _UserRoleFilter { all, user, admin }

enum _UserSort { name, created }

const int _minPasswordLength = 6;

String? _validatePassword(String password, {required bool required}) {
  if (password.isEmpty) {
    return required ? 'Ingresa una contraseña.' : null;
  }
  if (password.length < _minPasswordLength) {
    return 'Debe tener al menos $_minPasswordLength caracteres.';
  }
  if (RegExp(r'\s').hasMatch(password)) {
    return 'No puede contener espacios.';
  }
  if (!RegExp(r'[A-Za-z]').hasMatch(password)) {
    return 'Debe incluir al menos una letra.';
  }
  if (!RegExp(r'[0-9]').hasMatch(password)) {
    return 'Debe incluir al menos un número.';
  }
  return null;
}

String _friendlyError(Object error, String fallback) {
  final text = error.toString().toLowerCase();
  bool has(List<String> keys) => keys.any(text.contains);

  if (has(['email_exists', 'already registered', 'already been registered'])) {
    return 'Ya existe una cuenta con ese correo.';
  }
  if (has(['duplicate key', '23505']) && text.contains('username')) {
    return 'Ese nombre de usuario ya está en uso.';
  }
  if (has(['weak_password', 'password should'])) {
    return 'El servidor rechazó la contraseña por no cumplir sus requisitos.';
  }
  if (has([
    'socketexception',
    'failed to fetch',
    'clientexception',
    'timeout',
  ])) {
    return 'Sin conexión con el servidor. Revisa tu red e inténtalo otra vez.';
  }
  if (has(['401', '403', 'not authorized', 'jwt'])) {
    return 'Tu sesión expiró o no tienes permisos para esta acción.';
  }
  return fallback;
}

class _UsersTab extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> usersFuture;
  final AdminService adminService;
  final VoidCallback onRefresh;
  final VoidCallback onRetry;

  const _UsersTab({
    required this.usersFuture,
    required this.adminService,
    required this.onRefresh,
    required this.onRetry,
  });

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  static const int _pageSize = 10;

  final TextEditingController _searchController = TextEditingController();
  _UserStatusFilter _statusFilter = _UserStatusFilter.all;
  _UserRoleFilter _roleFilter = _UserRoleFilter.all;
  _UserSort _sort = _UserSort.created;
  bool _sortAscending = false;
  bool _showCharts = true;
  int _page = 0;
  final ScrollController _scrollController = ScrollController();
  final Set<String> _busyUserIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _refresh() {
    _page = 0;
    widget.onRefresh();
  }

  Future<void> _showUserForm({Map<String, dynamic>? user}) async {
    Map<String, dynamic>? managedUser;
    final userId = user?['id']?.toString();

    if (userId != null) {
      try {
        managedUser = await widget.adminService.getManagedUser(userId);
      } catch (error) {
        if (!mounted) return;
        _showMessage(
          _friendlyError(
            error,
            'No se pudieron cargar los datos de la cuenta.',
          ),
        );
        return;
      }
    }
    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _UserFormDialog(
        username: user?['username']?.toString() ?? '',
        email: managedUser?['email']?.toString() ?? '',
        isCreating: user == null,
        onSubmit: (values) async {
          if (userId == null) {
            await widget.adminService.createUser(
              email: values.email,
              password: values.password,
              username: values.username,
            );
          } else {
            await widget.adminService.updateManagedUser(
              userId: userId,
              username: values.username,
              email: values.email,
              password: values.password,
            );
          }
        },
      ),
    );
    if (saved != true || !mounted) return;

    _showMessage(
      userId == null
          ? 'La cuenta se creó correctamente.'
          : 'Los cambios se guardaron correctamente.',
      isError: false,
    );
    _refresh();
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final userId = user['id']?.toString();
    if (userId == null || !_startUserAction(userId)) return;

    final isActive = user['is_active'] != false;
    final username = _username(user);
    if (isActive && userId == Supabase.instance.client.auth.currentUser?.id) {
      _finishUserAction(userId);
      _showMessage('No puedes desactivar tu propia cuenta administrativa.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          isActive ? 'Desactivar cuenta' : 'Reactivar cuenta',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          isActive
              ? 'La cuenta de $username no podrá iniciar sesión. '
                    'Sus datos se conservarán y podrás reactivarla después.'
              : 'La cuenta de $username podrá volver a iniciar sesión.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isActive ? AppColors.warning : AppColors.success,
              foregroundColor: isActive ? AppColors.textPrimary : Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isActive ? 'Desactivar cuenta' : 'Reactivar cuenta'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      _finishUserAction(userId);
      return;
    }

    try {
      await widget.adminService.setUserStatus(userId, !isActive);
      if (!mounted) return;
      _showMessage(
        isActive ? 'Cuenta desactivada.' : 'Cuenta reactivada.',
        isError: false,
      );
      _refresh();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        _friendlyError(error, 'No se pudo cambiar el estado de la cuenta.'),
      );
    } finally {
      _finishUserAction(userId);
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final userId = user['id']?.toString();
    if (userId == null || !_startUserAction(userId)) return;

    final username = _username(user);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Eliminar cuenta permanentemente',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Se eliminará la cuenta de $username. Esta acción no se puede '
          'deshacer. Si la cuenta tiene registros relacionados, el sistema '
          'puede impedir la eliminación para proteger esos datos.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar cuenta'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      _finishUserAction(userId);
      return;
    }

    try {
      await widget.adminService.deleteUser(userId);
      if (!mounted) return;
      _showMessage('La cuenta se eliminó correctamente.', isError: false);
      _refresh();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        _friendlyError(
          error,
          'No se pudo eliminar la cuenta. Puede tener registros relacionados.',
        ),
      );
    } finally {
      _finishUserAction(userId);
    }
  }

  Future<void> _showUserDetails(Map<String, dynamic> user) async {
    final userId = user['id']?.toString();
    if (userId == null || !_startUserAction(userId)) return;

    try {
      final managedUser = await widget.adminService.getManagedUser(userId);
      if (!mounted) return;

      final action = await showDialog<_UserDetailsAction>(
        context: context,
        builder: (context) => _UserDetailsDialog(
          user: user,
          managedUser: managedUser,
          canDelete: userId != Supabase.instance.client.auth.currentUser?.id,
        ),
      );
      _finishUserAction(userId);
      if (!mounted) return;

      switch (action) {
        case _UserDetailsAction.edit:
          await _showUserForm(user: user);
          break;
        case _UserDetailsAction.toggleStatus:
          await _toggleUserStatus(user);
          break;
        case _UserDetailsAction.delete:
          await _deleteUser(user);
          break;
        case null:
          break;
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          _friendlyError(
            error,
            'No se pudieron cargar los detalles de la cuenta.',
          ),
        );
      }
    } finally {
      _finishUserAction(userId);
    }
  }

  bool _startUserAction(String userId) {
    if (_busyUserIds.contains(userId)) return false;
    setState(() => _busyUserIds.add(userId));
    return true;
  }

  void _finishUserAction(String userId) {
    if (!mounted || !_busyUserIds.contains(userId)) return;
    setState(() => _busyUserIds.remove(userId));
  }

  void _showMessage(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.success,
        ),
      );
  }

  List<Map<String, dynamic>> _filterUsers(List<Map<String, dynamic>> users) {
    final query = _searchController.text.trim().toLowerCase();
    return users.where((user) {
      final isActive = user['is_active'] != false;
      final role = user['role']?.toString() ?? 'user';
      final matchesStatus = switch (_statusFilter) {
        _UserStatusFilter.all => true,
        _UserStatusFilter.active => isActive,
        _UserStatusFilter.inactive => !isActive,
      };
      final matchesRole = switch (_roleFilter) {
        _UserRoleFilter.all => true,
        _UserRoleFilter.user => role == 'user',
        _UserRoleFilter.admin => role == 'admin',
      };
      final searchableValues = [
        user['username'],
        user['id'],
        user['role'],
      ].whereType<Object>().map((value) => value.toString().toLowerCase());
      final matchesSearch =
          query.isEmpty ||
          searchableValues.any((value) => value.contains(query));

      return matchesStatus && matchesRole && matchesSearch;
    }).toList();
  }

  void _updateFilters(VoidCallback update) {
    setState(() {
      update();
      _page = 0;
    });
  }

  void _clearFilters() => _updateFilters(() {
    _searchController.clear();
    _statusFilter = _UserStatusFilter.all;
    _roleFilter = _UserRoleFilter.all;
  });

  void _sortBy(_UserSort sort) => _updateFilters(() {
    _sortAscending = _sort == sort ? !_sortAscending : sort == _UserSort.name;
    _sort = sort;
  });

  List<Map<String, dynamic>> _sortUsers(List<Map<String, dynamic>> users) {
    return [...users]..sort((a, b) {
      final order = switch (_sort) {
        _UserSort.name => _username(
          a,
        ).toLowerCase().compareTo(_username(b).toLowerCase()),
        _UserSort.created => (a['created_at']?.toString() ?? '').compareTo(
          b['created_at']?.toString() ?? '',
        ),
      };
      return _sortAscending ? order : -order;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: widget.usersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return _ErrorState(
            message: 'No se pudieron cargar las cuentas de usuario.',
            onRetry: widget.onRetry,
          );
        }

        final users = snapshot.data ?? const <Map<String, dynamic>>[];
        final filteredUsers = _sortUsers(_filterUsers(users));
        final pageCount = (filteredUsers.length / _pageSize).ceil();
        if (pageCount > 0 && _page >= pageCount) _page = pageCount - 1;
        if (pageCount == 0) _page = 0;
        final start = _page * _pageSize;
        final end = start + _pageSize < filteredUsers.length
            ? start + _pageSize
            : filteredUsers.length;
        final pageUsers = filteredUsers.sublist(start, end);

        return Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          thickness: 6,
          radius: const Radius.circular(4),
          interactive: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                const SizedBox(height: 16),
                _buildSummary(users),
                const SizedBox(height: 14),
                _buildToolbar(filteredUsers.length, users.length),
                const SizedBox(height: 14),
                if (filteredUsers.isEmpty)
                  _buildEmptyState(users.isEmpty)
                else
                  _buildUsersTable(pageUsers, filteredUsers.length),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return PanelHeader(
      title: 'Usuarios',
      subtitle: 'Cuentas de la aplicación móvil y del panel',
      actions: [
        PanelChartsToggle(
          visible: _showCharts,
          onPressed: () => setState(() => _showCharts = !_showCharts),
        ),
        IconButton(
          tooltip: 'Actualizar lista',
          onPressed: widget.onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 20),
        ),
        FilledButton.icon(
          onPressed: () => _showUserForm(),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          label: const Text('Nuevo usuario'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(List<Map<String, dynamic>> users) {
    final total = users.length;
    final active = users.where((user) => user['is_active'] != false).length;
    final admins = users.where((user) => user['role'] == 'admin').length;
    final withAvatar = users
        .where(
          (user) => (user['avatar_url']?.toString().trim() ?? '').isNotEmpty,
        )
        .length;
    final recentStart = DateTime.now().subtract(const Duration(days: 30));
    final recent = users
        .where(
          (user) =>
              DateTime.tryParse(user['created_at']?.toString() ?? '')
                  ?.isAfter(recentStart) ??
              false,
        )
        .length;
    const chartHeight = 236.0;

    void toggleStatus(_UserStatusFilter value) => _updateFilters(
      () => _statusFilter = _statusFilter == value
          ? _UserStatusFilter.all
          : value,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelGrid(
          children: [
            PanelStat(
              icon: Icons.people_alt_outlined,
              label: 'Cuentas totales',
              value: '$total',
            ),
            PanelStat(
              icon: Icons.check_circle_outline_rounded,
              label: 'Activas',
              value: '$active',
              selected: _statusFilter == _UserStatusFilter.active,
              onTap: () => toggleStatus(_UserStatusFilter.active),
            ),
            PanelStat(
              icon: Icons.pause_circle_outline_rounded,
              label: 'Desactivadas',
              value: '${total - active}',
              selected: _statusFilter == _UserStatusFilter.inactive,
              onTap: () => toggleStatus(_UserStatusFilter.inactive),
            ),
            PanelStat(
              icon: Icons.admin_panel_settings_outlined,
              label: 'Administradores',
              value: '$admins',
              selected: _roleFilter == _UserRoleFilter.admin,
              onTap: () => _updateFilters(
                () => _roleFilter = _roleFilter == _UserRoleFilter.admin
                    ? _UserRoleFilter.all
                    : _UserRoleFilter.admin,
              ),
            ),
          ],
        ),
        if (_showCharts) ...[
          const SizedBox(height: 14),
          PanelGrid(
            minItemWidth: 420,
            maxColumns: 2,
            children: [
              PanelCard(
                title: 'Cuentas nuevas por mes',
                subtitle: 'Últimos 6 meses',
                height: chartHeight,
                child: PanelColumnChart(
                  unit: 'cuentas nuevas',
                  entries: _accountsByMonth(users),
                ),
              ),
              PanelCard(
                title: 'Estado de las cuentas',
                subtitle: 'Sobre el total de cuentas',
                height: chartHeight,
                child: PanelMeterList(
                  entries: [
                    (label: 'Activas', value: active, total: total),
                    (
                      label: 'Con foto de perfil',
                      value: withAvatar,
                      total: total,
                    ),
                    (
                      label: 'Nuevas en los últimos 30 días',
                      value: recent,
                      total: total,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<({String label, String detail, int value})> _accountsByMonth(
    List<Map<String, dynamic>> users,
  ) {
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final counts = <DateTime, int>{};
    for (final user in users) {
      final date = DateTime.tryParse(user['created_at']?.toString() ?? '')
          ?.toLocal();
      if (date == null) continue;
      final month = DateTime(date.year, date.month);
      counts[month] = (counts[month] ?? 0) + 1;
    }

    final now = DateTime.now();
    return List.generate(6, (index) {
      final month = DateTime(now.year, now.month - 5 + index);
      final name = months[month.month - 1];
      return (
        label: name,
        detail: '$name ${month.year}',
        value: counts[month] ?? 0,
      );
    });
  }

  Widget _buildToolbar(int resultCount, int total) {
    const statusOptions = {
      _UserStatusFilter.all: 'Todas',
      _UserStatusFilter.active: 'Activas',
      _UserStatusFilter.inactive: 'Desactivadas',
    };
    const roleOptions = {
      _UserRoleFilter.all: 'Todos',
      _UserRoleFilter.user: 'Usuarios',
      _UserRoleFilter.admin: 'Administradores',
    };
    final query = _searchController.text.trim();

    return PanelToolbar(
      search: PanelSearchField(
        controller: _searchController,
        hint: 'Buscar por nombre, ID o rol',
        onChanged: (_) => setState(() => _page = 0),
      ),
      trailing: [
        PanelFilter<_UserStatusFilter>(
          label: 'Estado',
          icon: Icons.toggle_on_outlined,
          value: _statusFilter,
          defaultValue: _UserStatusFilter.all,
          options: statusOptions,
          onChanged: (value) => _updateFilters(() => _statusFilter = value),
        ),
        PanelFilter<_UserRoleFilter>(
          label: 'Rol',
          icon: Icons.badge_outlined,
          value: _roleFilter,
          defaultValue: _UserRoleFilter.all,
          options: roleOptions,
          onChanged: (value) => _updateFilters(() => _roleFilter = value),
        ),
      ],
      resultLabel: resultCount == total
          ? '$total cuentas'
          : '$resultCount de $total cuentas',
      activeFilters: [
        if (query.isNotEmpty)
          (
            label: 'Búsqueda: $query',
            onRemove: () => _updateFilters(_searchController.clear),
          ),
        if (_statusFilter != _UserStatusFilter.all)
          (
            label: statusOptions[_statusFilter]!,
            onRemove: () =>
                _updateFilters(() => _statusFilter = _UserStatusFilter.all),
          ),
        if (_roleFilter != _UserRoleFilter.all)
          (
            label: roleOptions[_roleFilter]!,
            onRemove: () =>
                _updateFilters(() => _roleFilter = _UserRoleFilter.all),
          ),
      ],
      onClear: _clearFilters,
    );
  }

  Widget _buildUsersTable(List<Map<String, dynamic>> users, int totalCount) {
    Widget sortHeader(String label, _UserSort sort) => PanelSortHeader(
      label: label,
      active: _sort == sort,
      ascending: _sortAscending,
      onTap: () => _sortBy(sort),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        return Container(
          decoration: AppTheme.cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (isWide)
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: AppColors.surfaceElevated,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: sortHeader('Cuenta', _UserSort.name),
                      ),
                      const Expanded(flex: 2, child: _TableHeaderLabel('Rol')),
                      Expanded(
                        flex: 2,
                        child: sortHeader('Registro', _UserSort.created),
                      ),
                      const Expanded(
                        flex: 2,
                        child: _TableHeaderLabel('Estado'),
                      ),
                      const SizedBox(
                        width: 64,
                        child: _TableHeaderLabel('Acciones'),
                      ),
                    ],
                  ),
                ),
              for (final (index, user) in users.indexed) ...[
                if (index > 0) Divider(height: 1, color: AppColors.divider),
                if (isWide) _buildUserRow(user) else _buildCompactUserRow(user),
              ],
              _LocalPagination(
                count: totalCount,
                pageSize: _pageSize,
                page: _page,
                onPageChanged: (page) => setState(() => _page = page),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserRow(Map<String, dynamic> user) {
    final username = _username(user);
    final isBusy = _busyUserIds.contains(user['id']?.toString() ?? '');

    return InkWell(
      onTap: isBusy ? null : () => _showUserDetails(user),
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  ProfileAvatar(
                    name: username,
                    avatarUrl: user['avatar_url']?.toString(),
                    radius: 19,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _UserRoleBadge(role: user['role']?.toString() ?? 'user'),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                _formatDate(user['created_at']?.toString()),
                style: AppTheme.bodyStyle(),
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _UserStatusBadge(isActive: user['is_active'] != false),
              ),
            ),
            SizedBox(
              width: 64,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _buildUserActions(user),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserActions(Map<String, dynamic> user) {
    final id = user['id']?.toString() ?? '';
    final username = _username(user);
    final isActive = user['is_active'] != false;
    final isSelf = id == Supabase.instance.client.auth.currentUser?.id;

    if (_busyUserIds.contains(id)) {
      return SizedBox(
        width: 36,
        height: 36,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
      );
    }
    return PopupMenuButton<_UserRowAction>(
      tooltip: 'Acciones de $username',
      onSelected: (action) {
        switch (action) {
          case _UserRowAction.details:
            _showUserDetails(user);
            break;
          case _UserRowAction.edit:
            _showUserForm(user: user);
            break;
          case _UserRowAction.toggleStatus:
            _toggleUserStatus(user);
            break;
          case _UserRowAction.delete:
            _deleteUser(user);
            break;
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: _UserRowAction.details,
          child: ListTile(
            dense: true,
            leading: Icon(Icons.visibility_outlined),
            title: Text('Ver detalles'),
          ),
        ),
        const PopupMenuItem(
          value: _UserRowAction.edit,
          child: ListTile(
            dense: true,
            leading: Icon(Icons.edit_outlined),
            title: Text('Editar cuenta'),
          ),
        ),
        PopupMenuItem(
          value: _UserRowAction.toggleStatus,
          child: ListTile(
            dense: true,
            leading: Icon(
              isActive ? Icons.pause_circle_outline : Icons.play_circle_outline,
            ),
            title: Text(isActive ? 'Desactivar' : 'Reactivar'),
          ),
        ),
        if (!isSelf)
          PopupMenuItem(
            value: _UserRowAction.delete,
            child: ListTile(
              dense: true,
              leading: Icon(Icons.delete_outline, color: AppColors.error),
              title: Text(
                'Eliminar permanentemente',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ),
      ],
      child: Padding(
        padding: EdgeInsets.all(8),
        child: Icon(Icons.more_horiz_rounded, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _buildCompactUserRow(Map<String, dynamic> user) {
    final id = user['id']?.toString() ?? '';
    final username = _username(user);
    final isActive = user['is_active'] != false;
    final role = user['role']?.toString() ?? 'user';
    final isBusy = _busyUserIds.contains(id);

    return InkWell(
      onTap: isBusy ? null : () => _showUserDetails(user),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            ProfileAvatar(
              name: username,
              avatarUrl: user['avatar_url']?.toString(),
              radius: 17,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _UserRoleBadge(role: role),
                      _UserStatusBadge(isActive: isActive),
                      Text(
                        _formatDate(user['created_at']?.toString()),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            _buildUserActions(user),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool hasNoUsers) {
    if (hasNoUsers) {
      return const _EmptyState(
        icon: Icons.people_outline_rounded,
        message: 'Todavía no hay cuentas registradas.',
      );
    }
    return const _EmptyState(
      icon: Icons.search_off_rounded,
      message: 'No hay cuentas que coincidan con estos filtros.',
    );
  }

  String _username(Map<String, dynamic> user) {
    final username = user['username']?.toString().trim();
    return username == null || username.isEmpty ? 'Sin nombre' : username;
  }
}

enum _UserRowAction { details, edit, toggleStatus, delete }

enum _UserDetailsAction { edit, toggleStatus, delete }

class _UserStatusBadge extends StatelessWidget {
  final bool isActive;

  const _UserStatusBadge({required this.isActive});

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? 'Activa' : 'Desactivada',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _UserRoleBadge extends StatelessWidget {
  final String role;

  const _UserRoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == 'admin';
    final color = isAdmin ? AppColors.info : AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline,
          color: color,
          size: 17,
        ),
        const SizedBox(width: 6),
        Text(
          isAdmin ? 'Administrador' : 'Usuario',
          style: TextStyle(color: color, fontSize: 12),
        ),
      ],
    );
  }
}

class _UserFormValues {
  final String username;
  final String email;
  final String password;

  const _UserFormValues({
    required this.username,
    required this.email,
    required this.password,
  });
}

class _UserFormDialog extends StatefulWidget {
  final String username;
  final String email;
  final bool isCreating;
  final Future<void> Function(_UserFormValues values) onSubmit;

  const _UserFormDialog({
    required this.username,
    required this.email,
    required this.isCreating,
    required this.onSubmit,
  });

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _saving = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.username);
    _emailController = TextEditingController(text: widget.email);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _serverError = null;
    });

    try {
      await widget.onSubmit(
        _UserFormValues(
          username: _usernameController.text.trim(),
          email: _emailController.text.trim().toLowerCase(),
          password: _passwordController.text,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _serverError = _friendlyError(
          error,
          widget.isCreating
              ? 'No se pudo crear la cuenta.'
              : 'No se pudieron guardar los cambios.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48)
        .clamp(0.0, 440.0)
        .toDouble();

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          widget.isCreating ? 'Crear cuenta' : 'Editar cuenta',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SizedBox(
          width: dialogWidth,
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _usernameController,
                    enabled: !_saving,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de usuario',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.isEmpty) return 'Ingresa un nombre de usuario.';
                      if (name != widget.username && name.length < 3) {
                        return 'Debe tener al menos 3 caracteres.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    enabled: !_saving,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) {
                        return 'Ingresa un correo electrónico.';
                      }
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(email)) {
                        return 'Ingresa un correo válido.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_saving,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: widget.isCreating
                          ? 'Contraseña temporal'
                          : 'Nueva contraseña (opcional)',
                      helperText: widget.isCreating
                          ? 'Mínimo $_minPasswordLength caracteres, '
                                'con letras y números.'
                          : 'Vacía para conservar la actual.',
                      helperMaxLines: 2,
                      errorMaxLines: 2,
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Mostrar contraseña'
                            : 'Ocultar contraseña',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => _validatePassword(
                      value ?? '',
                      required: widget.isCreating,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmController,
                    enabled: !_saving,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Confirmar contraseña',
                      prefixIcon: Icon(Icons.lock_reset_rounded),
                    ),
                    validator: (value) => value == _passwordController.text
                        ? null
                        : 'Las contraseñas no coinciden.',
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_serverError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _serverError!,
                      style: TextStyle(color: AppColors.error, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(widget.isCreating ? 'Crear cuenta' : 'Guardar cambios'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _UserDetailsDialog extends StatelessWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> managedUser;
  final bool canDelete;

  const _UserDetailsDialog({
    required this.user,
    required this.managedUser,
    required this.canDelete,
  });

  @override
  Widget build(BuildContext context) {
    final username = user['username']?.toString().trim();
    final displayName = username == null || username.isEmpty
        ? 'Sin nombre'
        : username;
    final isActive = user['is_active'] != false;
    final userId = user['id']?.toString() ?? '';

    return AlertDialog(
      backgroundColor: AppColors.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 16, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      title: Row(
        children: [
          ProfileAvatar(
            name: displayName,
            avatarUrl: user['avatar_url']?.toString(),
            radius: 23,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                _UserStatusBadge(isActive: isActive),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _UserDetailRow(label: 'Correo', value: managedUser['email']),
              _UserDetailRow(label: 'Nombre', value: user['username']),
              _UserDetailRow(
                label: 'Rol',
                value: managedUser['role'] ?? user['role'],
              ),
              _UserDetailRow(label: 'ID', value: userId),
              _UserDetailRow(label: 'Registrado', value: user['created_at']),
            ],
          ),
        ),
      ),
      actions: [
        if (canDelete)
          TextButton.icon(
            onPressed: () => Navigator.pop(context, _UserDetailsAction.delete),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Eliminar'),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
          ),
        TextButton.icon(
          onPressed: () =>
              Navigator.pop(context, _UserDetailsAction.toggleStatus),
          icon: Icon(
            isActive
                ? Icons.pause_circle_outline_rounded
                : Icons.play_circle_outline_rounded,
          ),
          label: Text(isActive ? 'Desactivar' : 'Reactivar'),
          style: TextButton.styleFrom(
            foregroundColor: isActive ? AppColors.warning : AppColors.success,
          ),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, _UserDetailsAction.edit),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Editar'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _UserDetailRow extends StatelessWidget {
  final String label;
  final Object? value;

  const _UserDetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final text = value?.toString().trim();
    final displayValue = text == null || text.isEmpty ? 'No disponible' : text;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              label == 'Registrado' ? _formatDate(displayValue) : displayValue,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
