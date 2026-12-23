part of '../admin_dashboard_screen.dart';

class _GamificationTab extends StatefulWidget {
  final AdminService adminService;

  const _GamificationTab({required this.adminService});

  @override
  State<_GamificationTab> createState() => _GamificationTabState();
}

class _GamificationTabState extends State<_GamificationTab> {
  static const int _pageSize = 15;
  static const String _all = 'Todas';

  /// Tope de registros que Supabase entrega en una consulta.
  static const int _summaryLimit = 1000;

  static const Map<String, String> _difficulties = {
    'facil': 'Fácil',
    'medio': 'Media',
    'dificil': 'Difícil',
  };

  final TextEditingController _achievementSearchController =
      TextEditingController();
  final TextEditingController _triviaSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late Future<AdminPageResult> _achievementsFuture;
  late Future<AdminPageResult> _triviasFuture;
  late Future<_GamificationSummary> _summaryFuture;

  int _achievementPage = 0;
  int _triviaPage = 0;
  bool _showAchievements = true;
  String _difficulty = _all;
  String _category = _all;
  String _triviaStatus = _all;
  Timer? _achievementDebounce;
  Timer? _triviaDebounce;

  @override
  void initState() {
    super.initState();
    _reloadSummary();
    _reloadAchievements();
    _reloadTrivias();
  }

  @override
  void dispose() {
    _achievementDebounce?.cancel();
    _triviaDebounce?.cancel();
    _achievementSearchController.dispose();
    _triviaSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _reloadSummary() {
    // Con llaves: setState falla si la función devuelve el Future.
    setState(() {
      _summaryFuture = _loadSummary();
    });
  }

  /// Totales y repartos, con las mismas consultas de las listas.
  Future<_GamificationSummary> _loadSummary() async {
    final (achievements, trivias) = await (
      widget.adminService.getAchievementsPage(page: 0, pageSize: 1),
      widget.adminService.getTriviasPage(page: 0, pageSize: _summaryLimit),
    ).wait;
    return _GamificationSummary(
      achievementCount: achievements.count,
      triviaCount: trivias.count,
      trivias: trivias.items,
    );
  }

  void _refresh() {
    _reloadSummary();
    _reloadAchievements();
    _reloadTrivias();
  }

  void _filterTrivias(VoidCallback update) {
    update();
    _triviaPage = 0;
    _reloadTrivias();
  }

  void _clearTriviaFilters() => _filterTrivias(() {
    _triviaSearchController.clear();
    _difficulty = _all;
    _category = _all;
    _triviaStatus = _all;
  });

  /// Presionar el filtro activo lo quita.
  String _toggle(String current, String value) =>
      current == value ? _all : value;

  void _reloadAchievements() {
    _achievementDebounce?.cancel();
    setState(() {
      _achievementsFuture = widget.adminService.getAchievementsPage(
        page: _achievementPage,
        pageSize: _pageSize,
        search: _achievementSearchController.text.trim(),
      );
    });
  }

  void _reloadTrivias() {
    _triviaDebounce?.cancel();
    setState(() {
      _triviasFuture = widget.adminService.getTriviasPage(
        page: _triviaPage,
        pageSize: _pageSize,
        search: _triviaSearchController.text.trim(),
        difficulty: _difficulty,
        category: _category,
        isActive: switch (_triviaStatus) {
          'Activas' => true,
          'Desactivadas' => false,
          _ => null,
        },
      );
    });
  }

  Future<void> _editAchievement([Map<String, dynamic>? achievement]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _AchievementEditorDialog(achievement: achievement),
    );
    if (payload == null || !mounted) return;

    try {
      if (achievement == null) {
        await widget.adminService.createAchievement(payload);
      } else {
        await widget.adminService.updateAchievement(
          (achievement['id'] as num).toInt(),
          payload,
        );
      }
      if (!mounted) return;
      _achievementPage = 0;
      _reloadSummary();
      _reloadAchievements();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            achievement == null
                ? 'Logro creado correctamente.'
                : 'Logro actualizado correctamente.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo guardar el logro. ${_achievementError(error)}',
          ),
        ),
      );
    }
  }

  String _achievementError(Object error) => switch (error) {
    AchievementNotChangedException() =>
      'Ya no existe o tu cuenta no tiene permiso en Supabase para cambiarlo.',
    PostgrestException(code: '42501') =>
      'Tu cuenta no tiene permiso en Supabase para hacerlo.',
    PostgrestException(code: '23503') =>
      'Está en uso, por ejemplo porque un usuario ya lo obtuvo.',
    PostgrestException(code: '23505') => 'Ya existe un logro con esos datos.',
    PostgrestException(:final message) => message,
    _ => 'Revisa tu conexión e inténtalo de nuevo.',
  };

  Future<void> _deleteAchievement(Map<String, dynamic> achievement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Eliminar logro'),
        content: Text(
          'Se eliminará "${achievement['name'] ?? 'este logro'}". '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.adminService.deleteAchievement(
        (achievement['id'] as num).toInt(),
      );
      if (!mounted) return;
      _achievementPage = 0;
      _reloadSummary();
      _reloadAchievements();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logro eliminado correctamente.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo eliminar el logro. ${_achievementError(error)}',
          ),
        ),
      );
    }
  }

  Future<void> _editTrivia([Map<String, dynamic>? trivia]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TriviaEditorDialog(trivia: trivia),
    );
    if (payload == null || !mounted) return;

    try {
      if (trivia == null) {
        await widget.adminService.createTrivia(payload);
      } else {
        final id = (trivia['id'] as num).toInt();
        await widget.adminService.updateTrivia(id, payload);
      }
      if (!mounted) return;
      _triviaPage = 0;
      _reloadSummary();
      _reloadTrivias();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trivia == null
                ? 'Pregunta creada correctamente.'
                : 'Pregunta actualizada correctamente.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la pregunta: $error')),
      );
    }
  }

  Future<void> _setTriviaActive(
    Map<String, dynamic> trivia,
    bool isActive,
  ) async {
    try {
      await widget.adminService.setTriviaActive(
        (trivia['id'] as num).toInt(),
        isActive,
      );
      if (!mounted) return;
      _reloadSummary();
      _reloadTrivias();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isActive
                ? 'Pregunta activada y disponible en Mobile.'
                : 'Pregunta desactivada y retirada de Mobile.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo cambiar el estado: $error')),
      );
    }
  }

  Future<void> _deleteTrivia(Map<String, dynamic> trivia) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Eliminar pregunta',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          'Esta acción es permanente. ¿Quieres eliminar esta pregunta?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Eliminar', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.adminService.deleteTrivia((trivia['id'] as num).toInt());
      if (!mounted) return;
      _triviaPage = 0;
      _reloadSummary();
      _reloadTrivias();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pregunta eliminada.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la pregunta: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
            PanelHeader(
              title: 'Gamificación',
              subtitle: 'Logros y preguntas de trivia de la aplicación móvil',
              actions: [
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                FilledButton.icon(
                  onPressed: () =>
                      _showAchievements ? _editAchievement() : _editTrivia(),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    _showAchievements ? 'Nuevo logro' : 'Nueva pregunta',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<_GamificationSummary>(
              future: _summaryFuture,
              builder: (context, snapshot) => _buildSummary(snapshot),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: AppColors.textSecondary,
                  selectedForegroundColor: AppColors.primary,
                  selectedBackgroundColor: AppColors.primaryLight,
                  side: BorderSide(color: AppColors.divider),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.emoji_events_outlined, size: 18),
                    label: Text('Logros'),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.quiz_outlined, size: 18),
                    label: Text('Trivias'),
                  ),
                ],
                selected: {_showAchievements},
                onSelectionChanged: (selection) =>
                    setState(() => _showAchievements = selection.first),
              ),
            ),
            const SizedBox(height: 14),
            if (_showAchievements)
              _buildPage(
                future: _achievementsFuture,
                errorMessage: 'No se pudieron cargar los logros.',
                onRetry: _reloadAchievements,
                builder: _buildAchievements,
              )
            else
              _buildPage(
                future: _triviasFuture,
                errorMessage: 'No se pudieron cargar las trivias.',
                onRetry: _reloadTrivias,
                builder: _buildTrivias,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(AsyncSnapshot<_GamificationSummary> snapshot) {
    if (snapshot.hasError) {
      return _ErrorState(
        message: 'No se pudo cargar el resumen.',
        onRetry: _reloadSummary,
      );
    }
    final summary = snapshot.data;
    String figure(int? value) => value == null ? '…' : '$value';

    void showTrivias(VoidCallback update) {
      _showAchievements = false;
      _filterTrivias(update);
    }

    final stats = PanelGrid(
      children: [
        PanelStat(
          icon: Icons.emoji_events_outlined,
          label: 'Logros',
          value: figure(summary?.achievementCount),
          onTap: () => setState(() => _showAchievements = true),
        ),
        PanelStat(
          icon: Icons.quiz_outlined,
          label: 'Preguntas de trivia',
          value: figure(summary?.triviaCount),
          onTap: () => showTrivias(() => _triviaStatus = _all),
        ),
        PanelStat(
          icon: Icons.check_circle_outline_rounded,
          label: 'Preguntas activas',
          value: figure(summary?.activeCount),
          selected: !_showAchievements && _triviaStatus == 'Activas',
          onTap: () => showTrivias(
            () => _triviaStatus = _toggle(_triviaStatus, 'Activas'),
          ),
        ),
        PanelStat(
          icon: Icons.pause_circle_outline_rounded,
          label: 'Preguntas desactivadas',
          value: figure(
            summary == null
                ? null
                : summary.trivias.length - summary.activeCount,
          ),
          selected: !_showAchievements && _triviaStatus == 'Desactivadas',
          onTap: () => showTrivias(
            () => _triviaStatus = _toggle(_triviaStatus, 'Desactivadas'),
          ),
        ),
      ],
    );
    if (_showAchievements || summary == null || summary.trivias.isEmpty) {
      return stats;
    }

    final byDifficulty = summary.countBy('difficulty');
    final byCategory = summary.countBy('category').entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    const chartHeight = 326.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stats,
        const SizedBox(height: 14),
        PanelGrid(
          minItemWidth: 420,
          maxColumns: 2,
          children: [
            PanelCard(
              title: 'Preguntas por categoría',
              subtitle: 'Presiona una para filtrar',
              height: chartHeight,
              child: PanelBarList(
                unit: 'preguntas',
                emptyMessage: 'Las preguntas no tienen categoría.',
                entries: [
                  for (final entry in byCategory.take(5))
                    PanelBarEntry(
                      entry.key,
                      entry.value,
                      onTap: () => showTrivias(
                        () => _category = _toggle(_category, entry.key),
                      ),
                    ),
                ],
              ),
            ),
            PanelCard(
              title: 'Preguntas por dificultad',
              subtitle: 'Presiona una para filtrar',
              height: chartHeight,
              child: PanelBarList(
                unit: 'preguntas',
                entries: [
                  for (final entry in _difficulties.entries)
                    PanelBarEntry(
                      entry.value,
                      byDifficulty[entry.key] ?? 0,
                      onTap: () => showTrivias(
                        () => _difficulty = _toggle(_difficulty, entry.key),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Mantiene visible la página anterior mientras llega la siguiente.
  Widget _buildPage({
    required Future<AdminPageResult> future,
    required String errorMessage,
    required VoidCallback onRetry,
    required Widget Function(AdminPageResult) builder,
  }) {
    return FutureBuilder<AdminPageResult>(
      key: ValueKey(_showAchievements),
      future: future,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        if (snapshot.hasError && !waiting) {
          return _ErrorState(message: errorMessage, onRetry: onRetry);
        }
        final page = snapshot.data;
        if (page == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        return Opacity(opacity: waiting ? 0.6 : 1, child: builder(page));
      },
    );
  }

  Widget _buildAchievements(AdminPageResult page) {
    final query = _achievementSearchController.text.trim();
    void clear() {
      _achievementSearchController.clear();
      _achievementPage = 0;
      _reloadAchievements();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelToolbar(
          search: PanelSearchField(
            controller: _achievementSearchController,
            hint: 'Buscar logros por nombre',
            onChanged: (_) {
              _achievementDebounce?.cancel();
              _achievementDebounce = Timer(
                const Duration(milliseconds: 400),
                () {
                  _achievementPage = 0;
                  _reloadAchievements();
                },
              );
            },
          ),
          resultLabel: page.count == 1 ? '1 logro' : '${page.count} logros',
          activeFilters: [
            if (query.isNotEmpty) (label: 'Búsqueda: $query', onRemove: clear),
          ],
          onClear: clear,
        ),
        const SizedBox(height: 14),
        if (page.count == 0)
          _EmptyState(
            icon: Icons.emoji_events_outlined,
            message: query.isEmpty
                ? 'Todavía no hay logros. Crea el primero.'
                : 'No hay logros que coincidan con la búsqueda.',
          )
        else ...[
          PanelGrid(
            minItemWidth: 300,
            children: [
              for (final achievement in page.items)
                _AchievementCard(
                  key: ValueKey(achievement['id']),
                  achievement: achievement,
                  onEdit: () => _editAchievement(achievement),
                  onDelete: () => _deleteAchievement(achievement),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _LocalPagination(
            count: page.count,
            pageSize: _pageSize,
            page: _achievementPage,
            onPageChanged: (index) {
              _achievementPage = index;
              _reloadAchievements();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildTrivias(AdminPageResult page) {
    final query = _triviaSearchController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FutureBuilder<_GamificationSummary>(
          future: _summaryFuture,
          builder: (context, snapshot) {
            final categories =
                snapshot.data?.countBy('category').keys.toList() ?? <String>[];
            categories.sort();
            return PanelToolbar(
              search: PanelSearchField(
                controller: _triviaSearchController,
                hint: 'Buscar en las preguntas',
                onChanged: (_) {
                  _triviaDebounce?.cancel();
                  _triviaDebounce = Timer(
                    const Duration(milliseconds: 400),
                    () => _filterTrivias(() {}),
                  );
                },
              ),
              trailing: [
                PanelFilter<String>(
                  label: 'Categoría',
                  icon: Icons.category_outlined,
                  value: _category,
                  defaultValue: _all,
                  options: {
                    _all: 'Todas las categorías',
                    for (final name in categories) name: name,
                  },
                  onChanged: (value) => _filterTrivias(() => _category = value),
                ),
                PanelFilter<String>(
                  label: 'Dificultad',
                  icon: Icons.speed_rounded,
                  value: _difficulty,
                  defaultValue: _all,
                  options: const {_all: 'Todas', ..._difficulties},
                  onChanged: (value) =>
                      _filterTrivias(() => _difficulty = value),
                ),
                PanelFilter<String>(
                  label: 'Estado',
                  icon: Icons.toggle_on_outlined,
                  value: _triviaStatus,
                  defaultValue: _all,
                  options: const {
                    _all: 'Todas',
                    'Activas': 'Activas',
                    'Desactivadas': 'Desactivadas',
                  },
                  onChanged: (value) =>
                      _filterTrivias(() => _triviaStatus = value),
                ),
              ],
              resultLabel: page.count == 1
                  ? '1 pregunta'
                  : '${page.count} preguntas',
              activeFilters: [
                if (query.isNotEmpty)
                  (
                    label: 'Búsqueda: $query',
                    onRemove: () =>
                        _filterTrivias(_triviaSearchController.clear),
                  ),
                if (_category != _all)
                  (
                    label: _category,
                    onRemove: () => _filterTrivias(() => _category = _all),
                  ),
                if (_difficulty != _all)
                  (
                    label: 'Dificultad: ${_difficulties[_difficulty]}',
                    onRemove: () => _filterTrivias(() => _difficulty = _all),
                  ),
                if (_triviaStatus != _all)
                  (
                    label: _triviaStatus,
                    onRemove: () => _filterTrivias(() => _triviaStatus = _all),
                  ),
              ],
              onClear: _clearTriviaFilters,
            );
          },
        ),
        const SizedBox(height: 14),
        if (page.count == 0)
          const _EmptyState(
            icon: Icons.quiz_outlined,
            message: 'No hay preguntas que coincidan con los filtros.',
          )
        else
          Container(
            decoration: AppTheme.cardDecoration(),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, trivia) in page.items.indexed) ...[
                  if (index > 0) Divider(height: 1, color: AppColors.divider),
                  _TriviaRow(
                    key: ValueKey(trivia['id']),
                    trivia: trivia,
                    difficulty:
                        _difficulties[trivia['difficulty']] ??
                        trivia['difficulty']?.toString() ??
                        'Sin dificultad',
                    onEdit: () => _editTrivia(trivia),
                    onDelete: () => _deleteTrivia(trivia),
                    onActiveChanged: (value) => _setTriviaActive(trivia, value),
                  ),
                ],
                _LocalPagination(
                  count: page.count,
                  pageSize: _pageSize,
                  page: _triviaPage,
                  onPageChanged: (index) {
                    _triviaPage = index;
                    _reloadTrivias();
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _GamificationSummary {
  final int achievementCount;
  final int triviaCount;
  final List<Map<String, dynamic>> trivias;

  const _GamificationSummary({
    required this.achievementCount,
    required this.triviaCount,
    required this.trivias,
  });

  int get activeCount =>
      trivias.where((trivia) => trivia['is_active'] != false).length;

  Map<String, int> countBy(String field) {
    final counts = <String, int>{};
    for (final trivia in trivias) {
      final value = trivia[field]?.toString() ?? '';
      if (value.trim().isEmpty) continue;
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return counts;
  }
}

class _AchievementCard extends StatelessWidget {
  final Map<String, dynamic> achievement;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AchievementCard({
    super.key,
    required this.achievement,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final description = achievement['description']?.toString().trim() ?? '';
    return Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
      decoration: AppTheme.cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.military_tech_outlined,
              size: 23,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement['name']?.toString() ?? 'Logro',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description.isEmpty ? 'Sin descripción' : description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle().copyWith(height: 1.3),
                ),
              ],
            ),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Acciones del logro',
            color: AppColors.surface,
            icon: Icon(
              Icons.more_vert_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              PopupMenuItem(value: onEdit, child: const Text('Editar')),
              PopupMenuItem(
                value: onDelete,
                child: Text(
                  'Eliminar',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TriviaRow extends StatelessWidget {
  final Map<String, dynamic> trivia;
  final String difficulty;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onActiveChanged;

  const _TriviaRow({
    super.key,
    required this.trivia,
    required this.difficulty,
    required this.onEdit,
    required this.onDelete,
    required this.onActiveChanged,
  });

  @override
  Widget build(BuildContext context) {
    final options = trivia['options'] is List
        ? trivia['options'] as List
        : const [];
    final correct = (trivia['correct_answer'] as num?)?.toInt() ?? -1;
    final answer = correct >= 0 && correct < options.length
        ? options[correct].toString()
        : null;
    final isActive = trivia['is_active'] != false;
    final category = trivia['category']?.toString().trim() ?? '';

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          trivia['question']?.toString() ?? '',
          style: TextStyle(
            color: isActive ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _TriviaTag(category.isEmpty ? 'General' : category),
            _TriviaTag(difficulty),
            _TriviaTag('${options.length} opciones'),
            if (answer != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      answer,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(isActive ? 'Activa' : 'Desactivada', style: AppTheme.bodyStyle()),
        const SizedBox(width: 6),
        Transform.scale(
          scale: 0.8,
          child: Switch(
            value: isActive,
            activeTrackColor: AppColors.primary,
            onChanged: onActiveChanged,
          ),
        ),
        IconButton(
          tooltip: 'Editar pregunta',
          onPressed: onEdit,
          color: AppColors.textSecondary,
          icon: const Icon(Icons.edit_outlined, size: 18),
        ),
        IconButton(
          tooltip: 'Eliminar pregunta',
          onPressed: onDelete,
          color: AppColors.error,
          icon: const Icon(Icons.delete_outline, size: 18),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 620
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [content, actions],
              )
            : Row(
                children: [
                  Expanded(child: content),
                  const SizedBox(width: 16),
                  actions,
                ],
              ),
      ),
    );
  }
}

class _TriviaTag extends StatelessWidget {
  final String text;

  const _TriviaTag(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
      ),
    );
  }
}

class _AchievementEditorDialog extends StatefulWidget {
  final Map<String, dynamic>? achievement;

  const _AchievementEditorDialog({required this.achievement});

  @override
  State<_AchievementEditorDialog> createState() =>
      _AchievementEditorDialogState();
}

/// Requisitos que sabe calcular la función get_my_achievements de Supabase.
const _achievementRequirements = {
  'detections': 'Avistamientos guardados',
  'species': 'Especies distintas',
  'trivia_correct': 'Aciertos en trivia',
  'xp': 'XP reunido',
};

class _AchievementEditorDialogState extends State<_AchievementEditorDialog> {
  late final TextEditingController _valueController;
  String? _requirementType;
  String? _valueError;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.achievement?['name']?.toString() ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.achievement?['description']?.toString() ?? '',
    );
    _valueController = TextEditingController(
      text: widget.achievement?['requirement_value']?.toString() ?? '',
    );
    final type = widget.achievement == null
        ? 'detections'
        : widget.achievement?['requirement_type']?.toString();
    _requirementType = _achievementRequirements.containsKey(type) ? type : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48)
        .clamp(0.0, 420.0)
        .toDouble();
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.achievement == null ? 'Nuevo logro' : 'Editar logro'),
      content: SizedBox(
        width: dialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Nombre',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _requirementType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Se obtiene por'),
              items: [
                for (final MapEntry(:key, :value)
                    in _achievementRequirements.entries)
                  DropdownMenuItem(value: key, child: Text(value)),
              ],
              onChanged: (value) => setState(() => _requirementType = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _valueController,
              keyboardType: TextInputType.number,
              onChanged: (_) {
                if (_valueError != null) setState(() => _valueError = null);
              },
              decoration: InputDecoration(
                labelText: 'Meta',
                hintText: 'Por ejemplo, 10',
                errorText: _valueError,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() => _nameError = 'Escribe un nombre para el logro.');
              return;
            }
            final value = int.tryParse(_valueController.text.trim());
            if (_requirementType == null || value == null || value <= 0) {
              setState(
                () => _valueError =
                    'Elige cómo se obtiene y una meta mayor que 0.',
              );
              return;
            }
            Navigator.pop(context, {
              'name': name,
              'description': _descriptionController.text.trim(),
              'requirement_type': _requirementType,
              'requirement_value': value,
            });
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
