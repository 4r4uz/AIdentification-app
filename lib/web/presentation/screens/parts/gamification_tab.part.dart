part of '../admin_dashboard_screen.dart';

class _GamificationTab extends StatefulWidget {
  final AdminService adminService;

  const _GamificationTab({required this.adminService});

  @override
  State<_GamificationTab> createState() => _GamificationTabState();
}

class _GamificationTabState extends State<_GamificationTab> {
  static const int _pageSize = 15;

  final TextEditingController _achievementSearchController =
      TextEditingController();
  final TextEditingController _triviaSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late Future<AdminPageResult> _achievementsFuture;
  late Future<AdminPageResult> _triviasFuture;

  int _achievementPage = 0;
  int _triviaPage = 0;
  bool _showAchievements = true;
  String _difficulty = 'Todas';
  String _triviaStatus = 'Todas';
  Timer? _achievementDebounce;
  Timer? _triviaDebounce;

  @override
  void initState() {
    super.initState();
    _reloadAchievements();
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
        SnackBar(content: Text('No se pudo guardar el logro: $error')),
      );
    }
  }

  Future<void> _deleteAchievement(Map<String, dynamic> achievement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Eliminar logro'),
        content: const Text('Esta acción no se puede deshacer.'),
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
      _reloadAchievements();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar el logro: $error')),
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

  Widget _pageTabs({
    required int count,
    required int currentPage,
    required ValueChanged<int> onPageChanged,
  }) {
    final pageCount = count == 0 ? 0 : ((count + _pageSize - 1) ~/ _pageSize);
    if (pageCount <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: pageCount,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final start = index * _pageSize + 1;
            final end = ((index + 1) * _pageSize).clamp(0, count);
            final selected = index == currentPage;
            return TextButton(
              onPressed: () => onPageChanged(index),
              style: TextButton.styleFrom(
                backgroundColor: selected
                    ? AppColors.primary
                    : AppColors.surfaceElevated,
                foregroundColor: selected
                    ? Colors.white
                    : AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text('$start-$end'),
            );
          },
        ),
      ),
    );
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.emoji_events_outlined),
                  label: Text('Logros'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.quiz_outlined),
                  label: Text('Trivias'),
                ),
              ],
              selected: {_showAchievements},
              onSelectionChanged: (selection) {
                final showAchievements = selection.first;
                setState(() => _showAchievements = showAchievements);
                if (showAchievements) {
                  _reloadAchievements();
                } else {
                  _reloadTrivias();
                }
              },
            ),
            const SizedBox(height: 14),
            if (_showAchievements) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Logros e insignias',
                      style: AppTheme.headingStyle(),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _editAchievement(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nuevo logro'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              TextField(
                controller: _achievementSearchController,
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
                style: TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Buscar logros por nombre...',
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<AdminPageResult>(
                future: _achievementsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _ErrorState(
                      message: 'No se pudieron cargar los logros.',
                      onRetry: _reloadAchievements,
                    );
                  }

                  final page = snapshot.data ?? const AdminPageResult.empty();
                  if (page.count == 0) {
                    return const _EmptyState(
                      icon: Icons.emoji_events_outlined,
                      message: 'No hay logros que coincidan con el filtro.',
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _pageTabs(
                        count: page.count,
                        currentPage: _achievementPage,
                        onPageChanged: (pageIndex) {
                          _achievementPage = pageIndex;
                          _reloadAchievements();
                        },
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = (constraints.maxWidth / 280)
                              .floor()
                              .clamp(1, 4);
                          return GridView.builder(
                            itemCount: page.items.length,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 2.2,
                                ),
                            itemBuilder: (context, index) {
                              final achievement = page.items[index];
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: AppTheme.cardDecoration(),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.military_tech,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            achievement['name']?.toString() ??
                                                'Logro',
                                            style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            achievement['description']
                                                    ?.toString() ??
                                                '',
                                            style: AppTheme.bodyStyle(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: 'Acciones del logro',
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          _editAchievement(achievement);
                                        } else if (action == 'delete') {
                                          _deleteAchievement(achievement);
                                        }
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Editar'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Eliminar'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
            if (!_showAchievements) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Preguntas de Trivia',
                      style: AppTheme.headingStyle(),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _editTrivia(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nueva pregunta'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final search = TextField(
                    controller: _triviaSearchController,
                    onChanged: (_) {
                      _triviaDebounce?.cancel();
                      _triviaDebounce = Timer(
                        const Duration(milliseconds: 400),
                        () {
                          _triviaPage = 0;
                          _reloadTrivias();
                        },
                      );
                    },
                    style: TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Buscar trivias...',
                      prefixIcon: Icon(
                        Icons.search,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                  final difficultyFilter = DropdownButtonFormField<String>(
                    initialValue: _difficulty,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Dificultad',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas')),
                      DropdownMenuItem(value: 'facil', child: Text('Fácil')),
                      DropdownMenuItem(value: 'medio', child: Text('Media')),
                      DropdownMenuItem(
                        value: 'dificil',
                        child: Text('Difícil'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      _difficulty = value;
                      _triviaPage = 0;
                      _reloadTrivias();
                    },
                  );
                  final statusFilter = DropdownButtonFormField<String>(
                    initialValue: _triviaStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Estado',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todos')),
                      DropdownMenuItem(
                        value: 'Activas',
                        child: Text('Activas'),
                      ),
                      DropdownMenuItem(
                        value: 'Desactivadas',
                        child: Text('Desactivadas'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      _triviaStatus = value;
                      _triviaPage = 0;
                      _reloadTrivias();
                    },
                  );

                  if (constraints.maxWidth < 680) {
                    return Column(
                      children: [
                        search,
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: difficultyFilter),
                            const SizedBox(width: 8),
                            Expanded(child: statusFilter),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: search),
                      const SizedBox(width: 12),
                      SizedBox(width: 160, child: difficultyFilter),
                      const SizedBox(width: 8),
                      SizedBox(width: 170, child: statusFilter),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              FutureBuilder<AdminPageResult>(
                future: _triviasFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _ErrorState(
                      message: 'No se pudieron cargar las trivias.',
                      onRetry: _reloadTrivias,
                    );
                  }

                  final page = snapshot.data ?? const AdminPageResult.empty();
                  if (page.count == 0) {
                    return const _EmptyState(
                      icon: Icons.quiz_outlined,
                      message: 'No hay trivias que coincidan con el filtro.',
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _pageTabs(
                        count: page.count,
                        currentPage: _triviaPage,
                        onPageChanged: (pageIndex) {
                          _triviaPage = pageIndex;
                          _reloadTrivias();
                        },
                      ),
                      Container(
                        decoration: AppTheme.cardDecoration(),
                        child: ListView.separated(
                          itemCount: page.items.length,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          separatorBuilder: (_, _) =>
                              Divider(color: AppColors.divider, height: 1),
                          itemBuilder: (context, index) {
                            final trivia = page.items[index];
                            final options = trivia['options'] is List
                                ? List<String>.from(trivia['options'] as List)
                                : const <String>[];
                            final correctIndex =
                                (trivia['correct_answer'] as num?)?.toInt() ??
                                -1;
                            final correctOption =
                                correctIndex >= 0 &&
                                    correctIndex < options.length
                                ? options[correctIndex]
                                : null;
                            final isActive = trivia['is_active'] != false;
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              title: Text(
                                trivia['question']?.toString() ?? '',
                                style: TextStyle(
                                  color: isActive
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Categoría: ${trivia['category'] ?? 'General'} · ${trivia['difficulty'] ?? 'facil'} · ${options.length} opciones',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (correctOption != null)
                                      Text(
                                        'Correcta: $correctOption',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              leading: Icon(
                                isActive
                                    ? Icons.quiz_outlined
                                    : Icons.do_not_disturb_on_outlined,
                                color: isActive
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              trailing: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                children: [
                                  Text(
                                    '+${trivia['points'] ?? 10} pts',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Editar pregunta',
                                    onPressed: () => _editTrivia(trivia),
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: isActive,
                                    activeTrackColor: AppColors.primary,
                                    onChanged: (value) =>
                                        _setTriviaActive(trivia, value),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Más acciones',
                                    onSelected: (action) {
                                      if (action == 'delete') {
                                        _deleteTrivia(trivia);
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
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

class _AchievementEditorDialogState extends State<_AchievementEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.achievement?['name']?.toString() ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.achievement?['description']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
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
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Descripción'),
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
            if (name.isEmpty) return;
            Navigator.pop(context, {
              'name': name,
              'description': _descriptionController.text.trim(),
            });
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
