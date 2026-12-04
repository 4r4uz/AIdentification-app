part of '../admin_dashboard_screen.dart';

class _GamificationTab extends StatefulWidget {
  final AdminService adminService;

  const _GamificationTab({required this.adminService});

  @override
  State<_GamificationTab> createState() => _GamificationTabState();
}

class _GamificationTabState extends State<_GamificationTab> {
  static const int _pageSize = 50;

  final TextEditingController _achievementSearchController =
      TextEditingController();
  final TextEditingController _triviaSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late Future<AdminPageResult> _achievementsFuture;
  late Future<AdminPageResult> _triviasFuture;

  int _achievementPage = 0;
  int _triviaPage = 0;
  String _difficulty = 'Todas';
  String _triviaStatus = 'Todas';
  Timer? _achievementDebounce;
  Timer? _triviaDebounce;

  @override
  void initState() {
    super.initState();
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

  void _reloadAchievements() {
    setState(() {
      _achievementsFuture = widget.adminService.getAchievementsPage(
        page: _achievementPage,
        pageSize: _pageSize,
        search: _achievementSearchController.text.trim(),
      );
    });
  }

  void _reloadTrivias() {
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
        title: const Text(
          'Eliminar pregunta',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: const Text(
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
            child: const Text(
              'Eliminar',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.adminService.deleteTrivia((trivia['id'] as num).toInt());
      if (!mounted) return;
      _reloadTrivias();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pregunta eliminada.')));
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
                    ? Colors.black
                    : AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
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
            Text('Logros e Insignias', style: AppTheme.headingStyle()),
            const SizedBox(height: 12),
            TextField(
              controller: _achievementSearchController,
              onChanged: (_) {
                _achievementDebounce?.cancel();
                _achievementDebounce = Timer(
                  const Duration(milliseconds: 300),
                  () {
                    _achievementPage = 0;
                    _reloadAchievements();
                  },
                );
              },
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                hintText: 'Buscar logros por nombre...',
                prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<AdminPageResult>(
              future: _achievementsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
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
                                  const Icon(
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
                                          style: const TextStyle(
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
            const SizedBox(height: 24),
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
                    foregroundColor: Colors.black,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _triviaSearchController,
                    onChanged: (_) {
                      _triviaDebounce?.cancel();
                      _triviaDebounce = Timer(
                        const Duration(milliseconds: 300),
                        () {
                          _triviaPage = 0;
                          _reloadTrivias();
                        },
                      );
                    },
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Buscar trivias...',
                      prefixIcon: Icon(
                        Icons.search,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _difficulty,
                    dropdownColor: AppColors.surfaceElevated,
                    style: const TextStyle(color: AppColors.textPrimary),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todas')),
                      DropdownMenuItem(value: 'facil', child: Text('Fácil')),
                      DropdownMenuItem(value: 'medio', child: Text('Medio')),
                      DropdownMenuItem(
                        value: 'dificil',
                        child: Text('Difícil'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _difficulty = value;
                        _triviaPage = 0;
                        _reloadTrivias();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _triviaStatus,
                    dropdownColor: AppColors.surfaceElevated,
                    style: const TextStyle(color: AppColors.textPrimary),
                    items: const [
                      DropdownMenuItem(value: 'Todas', child: Text('Todos')),
                      DropdownMenuItem(value: 'Activas', child: Text('Activas')),
                      DropdownMenuItem(
                        value: 'Desactivadas',
                        child: Text('Desactivadas'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _triviaStatus = value;
                        _triviaPage = 0;
                        _reloadTrivias();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<AdminPageResult>(
              future: _triviasFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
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
                            const Divider(color: AppColors.divider, height: 1),
                        itemBuilder: (context, index) {
                          final trivia = page.items[index];
                          final options = trivia['options'] is List
                              ? List<String>.from(trivia['options'] as List)
                              : const <String>[];
                          final correctIndex =
                              (trivia['correct_answer'] as num?)?.toInt() ?? -1;
                          final correctOption =
                              correctIndex >= 0 && correctIndex < options.length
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
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (correctOption != null)
                                    Text(
                                      'Correcta: $correctOption',
                                      style: const TextStyle(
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
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Editar pregunta',
                                  onPressed: () => _editTrivia(trivia),
                                  icon: const Icon(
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
        ),
      ),
    );
  }
}
