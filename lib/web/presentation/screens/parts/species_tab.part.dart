part of '../admin_dashboard_screen.dart';

enum _SpeciesSort { name, sightings, created }

class _SpeciesTab extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> speciesFuture;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onDelete;
  final VoidCallback onCreate;
  final VoidCallback onRetry;

  const _SpeciesTab({
    required this.speciesFuture,
    required this.onEdit,
    required this.onDelete,
    required this.onCreate,
    required this.onRetry,
  });

  @override
  State<_SpeciesTab> createState() => _SpeciesTabState();
}

class _SpeciesTabState extends State<_SpeciesTab> {
  static const int _pageSize = 20;
  static const String _all = '__all__';
  static const String _missing = '__missing__';

  String _searchQuery = '';
  String _selectedHabitat = _all;
  String _selectedPhoto = _all;
  String _selectedScientificName = _all;
  String _selectedSightingStatus = _all;
  String _selectedRegistrationPeriod = _all;
  DateTimeRange? _customRegistrationRange;
  _SpeciesSort _sort = _SpeciesSort.name;
  bool _sortAscending = true;
  bool _showCharts = true;
  bool _showTable = false;
  int _page = 0;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _updateFilters(VoidCallback update) {
    setState(() {
      update();
      _page = 0;
    });
  }

  /// Aplica un orden con su dirección habitual.
  void _setSort(_SpeciesSort sort) => _updateFilters(() {
    _sort = sort;
    _sortAscending = sort == _SpeciesSort.name;
  });

  void _sortByColumn(_SpeciesSort sort) {
    if (_sort != sort) return _setSort(sort);
    _updateFilters(() => _sortAscending = !_sortAscending);
  }

  List<Map<String, dynamic>> _sortSpecies(List<Map<String, dynamic>> species) {
    int byName(Map<String, dynamic> a, Map<String, dynamic> b) =>
        (a['name_common']?.toString().toLowerCase() ?? '').compareTo(
          b['name_common']?.toString().toLowerCase() ?? '',
        );
    return [...species]..sort((a, b) {
      final order = switch (_sort) {
        _SpeciesSort.name => byName(a, b),
        _SpeciesSort.sightings => _sightings(a).compareTo(_sightings(b)),
        _SpeciesSort.created => (a['created_at']?.toString() ?? '').compareTo(
          b['created_at']?.toString() ?? '',
        ),
      };
      if (order == 0) return byName(a, b);
      return _sortAscending ? order : -order;
    });
  }

  int _sightings(Map<String, dynamic> species) =>
      (species['sightings_count'] as num?)?.toInt() ?? 0;

  bool _hasText(Map<String, dynamic> species, String field) =>
      (species[field]?.toString().trim() ?? '').isNotEmpty;

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedHabitat = _all;
      _selectedPhoto = _all;
      _selectedScientificName = _all;
      _selectedSightingStatus = _all;
      _selectedRegistrationPeriod = _all;
      _customRegistrationRange = null;
      _page = 0;
    });
  }

  Future<void> _selectRegistrationPeriod(String period) async {
    if (period != 'custom') {
      setState(() {
        _selectedRegistrationPeriod = period;
        _customRegistrationRange = null;
        _page = 0;
      });
      return;
    }

    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1970),
      lastDate: todayStart,
      initialDateRange:
          _customRegistrationRange ??
          DateTimeRange(
            start: DateTime(today.year, today.month, today.day - 6),
            end: todayStart,
          ),
      helpText: 'Selecciona el período de registro',
    );
    if (!mounted || selectedRange == null) return;

    setState(() {
      _selectedRegistrationPeriod = 'custom';
      _customRegistrationRange = selectedRange;
      _page = 0;
    });
  }

  List<Map<String, dynamic>> _filterSpecies(
    List<Map<String, dynamic>> species,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(
      today.year,
      today.month,
      today.day,
      23,
      59,
      59,
      999,
      999,
    );
    final days = switch (_selectedRegistrationPeriod) {
      '30' => 30,
      '90' => 90,
      _ => null,
    };
    final recentStart = days == null
        ? null
        : DateTime(today.year, today.month, today.day - days + 1);
    final customRange = _customRegistrationRange;
    final query = _searchQuery;

    return species.where((item) {
      final commonName = item['name_common']?.toString() ?? '';
      final scientificName = item['name_scientific']?.toString() ?? '';
      final habitat = item['habitat']?.toString().trim() ?? '';
      final description = item['description']?.toString() ?? '';
      final imageUrl = item['image_url']?.toString().trim() ?? '';
      final sightingCount = (item['sightings_count'] as num?)?.toInt() ?? 0;

      final searchableText = '$commonName $scientificName $habitat $description'
          .toLowerCase();
      if (query.isNotEmpty && !searchableText.contains(query)) return false;

      if (_selectedHabitat == _missing && habitat.isNotEmpty) return false;
      if (_selectedHabitat != _all &&
          _selectedHabitat != _missing &&
          habitat.toLowerCase() != _selectedHabitat) {
        return false;
      }

      if (_selectedPhoto == 'with_photo' && imageUrl.isEmpty) return false;
      if (_selectedPhoto == 'without_photo' && imageUrl.isNotEmpty) {
        return false;
      }

      final hasScientificName = scientificName.trim().isNotEmpty;
      if (_selectedScientificName == 'with_name' && !hasScientificName) {
        return false;
      }
      if (_selectedScientificName == 'without_name' && hasScientificName) {
        return false;
      }
      if (_selectedSightingStatus == 'with_sightings' && sightingCount == 0) {
        return false;
      }
      if (_selectedSightingStatus == 'without_sightings' && sightingCount > 0) {
        return false;
      }

      if (recentStart != null || customRange != null) {
        final createdAt = DateTime.tryParse(
          item['created_at']?.toString() ?? '',
        )?.toLocal();
        if (createdAt == null) return false;
        if (recentStart != null && createdAt.isBefore(recentStart)) {
          return false;
        }
        if (createdAt.isAfter(todayEnd)) return false;
        if (customRange != null) {
          final rangeStart = DateTime(
            customRange.start.year,
            customRange.start.month,
            customRange.start.day,
          );
          final rangeEnd = DateTime(
            customRange.end.year,
            customRange.end.month,
            customRange.end.day,
            23,
            59,
            59,
            999,
            999,
          );
          if (createdAt.isBefore(rangeStart) || createdAt.isAfter(rangeEnd)) {
            return false;
          }
        }
      }
      return true;
    }).toList();
  }

  Widget _buildSummary(List<Map<String, dynamic>> species) {
    final total = species.length;
    int countWith(String field) =>
        species.where((item) => _hasText(item, field)).length;

    final seen = species.where((item) => _sightings(item) > 0).toList()
      ..sort((a, b) => _sightings(b).compareTo(_sightings(a)));
    final withImage = countWith('image_url');
    final totalSightings = species.fold<int>(
      0,
      (sum, item) => sum + _sightings(item),
    );
    const chartHeight = 344.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelGrid(
          children: [
            PanelStat(
              icon: Icons.pets_outlined,
              label: 'Especies en el catálogo',
              value: '$total',
            ),
            PanelStat(
              icon: Icons.visibility_outlined,
              label: 'Con avistamientos',
              value: '${seen.length}',
              selected: _selectedSightingStatus == 'with_sightings',
              onTap: () => _updateFilters(
                () => _selectedSightingStatus =
                    _selectedSightingStatus == 'with_sightings'
                    ? _all
                    : 'with_sightings',
              ),
            ),
            PanelStat(
              icon: Icons.travel_explore_outlined,
              label: 'Avistamientos registrados',
              value: '$totalSightings',
            ),
            PanelStat(
              icon: Icons.image_not_supported_outlined,
              label: 'Fichas sin imagen',
              value: '${total - withImage}',
              selected: _selectedPhoto == 'without_photo',
              onTap: () => _updateFilters(
                () => _selectedPhoto = _selectedPhoto == 'without_photo'
                    ? _all
                    : 'without_photo',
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
                title: 'Avistamientos por especie',
                subtitle: 'Presiona una especie para ver su ficha',
                height: chartHeight,
                child: PanelBarList(
                  unit: 'avistamientos',
                  emptyMessage: 'Ninguna especie tiene avistamientos todavía.',
                  entries: [
                    for (final item in seen.take(5))
                      PanelBarEntry(
                        item['name_common']?.toString() ?? 'Sin nombre',
                        _sightings(item),
                        onTap: () => _showSpeciesDetails(context, item),
                      ),
                  ],
                ),
              ),
              PanelCard(
                title: 'Estado de las fichas',
                subtitle: 'Especies que ya tienen cada dato',
                height: chartHeight,
                child: PanelMeterList(
                  entries: [
                    (label: 'Imagen', value: withImage, total: total),
                    (
                      label: 'Nombre científico',
                      value: countWith('name_scientific'),
                      total: total,
                    ),
                    (
                      label: 'Hábitat',
                      value: countWith('habitat'),
                      total: total,
                    ),
                    (
                      label: 'Descripción',
                      value: countWith('description'),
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

  Widget _buildToolbar(
    List<Map<String, dynamic>> filtered,
    int total,
    Map<String, String> habitatOptions,
  ) {
    final range = _customRegistrationRange;
    final habitats = {
      _all: 'Todos los hábitats',
      ...habitatOptions,
      _missing: 'Hábitat no especificado',
    };
    const sightingOptions = {
      _all: 'Todas',
      'with_sightings': 'Con avistamientos',
      'without_sightings': 'Sin avistamientos',
    };
    const photoOptions = {
      _all: 'Todas',
      'with_photo': 'Con imagen',
      'without_photo': 'Sin imagen',
    };
    const scientificOptions = {
      _all: 'Todas',
      'with_name': 'Con nombre científico',
      'without_name': 'Sin nombre científico',
    };
    final periodOptions = {
      _all: 'Cualquier fecha',
      '30': 'Últimos 30 días',
      '90': 'Últimos 90 días',
      'custom': _selectedRegistrationPeriod == 'custom' && range != null
          ? '${_formatSpeciesFilterDate(range.start)} a '
                '${_formatSpeciesFilterDate(range.end)}'
          : 'Elegir fechas',
    };

    return PanelToolbar(
      search: PanelSearchField(
        controller: _searchController,
        hint: 'Buscar por nombre, hábitat o descripción',
        onChanged: (query) =>
            _updateFilters(() => _searchQuery = query.trim().toLowerCase()),
      ),
      trailing: [
        SegmentedButton<bool>(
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
              value: false,
              icon: Icon(Icons.grid_view_rounded, size: 17),
              label: Text('Catálogo'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.table_rows_outlined, size: 17),
              label: Text('Tabla'),
            ),
          ],
          selected: {_showTable},
          onSelectionChanged: (value) =>
              setState(() => _showTable = value.first),
        ),
        OutlinedButton.icon(
          onPressed: filtered.isEmpty
              ? null
              : () {
                  CsvExporter.exportSpecies(filtered);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Exportadas ${filtered.length} especies'),
                    ),
                  );
                },
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            foregroundColor: AppColors.primary,
            side: BorderSide(color: AppColors.divider),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('Exportar'),
        ),
      ],
      filters: [
        PanelFilter<_SpeciesSort>(
          label: 'Orden',
          icon: Icons.sort_rounded,
          value: _sort,
          options: const {
            _SpeciesSort.name: 'Nombre',
            _SpeciesSort.sightings: 'Más avistadas',
            _SpeciesSort.created: 'Más recientes',
          },
          onChanged: _setSort,
        ),
        PanelFilter<String>(
          label: 'Hábitat',
          icon: Icons.forest_outlined,
          value: _selectedHabitat,
          defaultValue: _all,
          options: habitats,
          onChanged: (value) => _updateFilters(() => _selectedHabitat = value),
        ),
        PanelFilter<String>(
          label: 'Avistamientos',
          icon: Icons.visibility_outlined,
          value: _selectedSightingStatus,
          defaultValue: _all,
          options: sightingOptions,
          onChanged: (value) =>
              _updateFilters(() => _selectedSightingStatus = value),
        ),
        PanelFilter<String>(
          label: 'Imagen',
          icon: Icons.image_outlined,
          value: _selectedPhoto,
          defaultValue: _all,
          options: photoOptions,
          onChanged: (value) => _updateFilters(() => _selectedPhoto = value),
        ),
        PanelFilter<String>(
          label: 'Nombre científico',
          icon: Icons.science_outlined,
          value: _selectedScientificName,
          defaultValue: _all,
          options: scientificOptions,
          onChanged: (value) =>
              _updateFilters(() => _selectedScientificName = value),
        ),
        PanelFilter<String>(
          label: 'Fecha de registro',
          icon: Icons.calendar_month_outlined,
          value: _selectedRegistrationPeriod,
          defaultValue: _all,
          options: periodOptions,
          onChanged: _selectRegistrationPeriod,
        ),
      ],
      resultLabel: filtered.length == total
          ? '$total especies'
          : '${filtered.length} de $total especies',
      activeFilters: [
        if (_searchQuery.isNotEmpty)
          (
            label: 'Búsqueda: $_searchQuery',
            onRemove: () => _updateFilters(() {
              _searchQuery = '';
              _searchController.clear();
            }),
          ),
        if (_selectedHabitat != _all)
          (
            label: habitats[_selectedHabitat] ?? 'Hábitat',
            onRemove: () => _updateFilters(() => _selectedHabitat = _all),
          ),
        if (_selectedSightingStatus != _all)
          (
            label: sightingOptions[_selectedSightingStatus]!,
            onRemove: () =>
                _updateFilters(() => _selectedSightingStatus = _all),
          ),
        if (_selectedPhoto != _all)
          (
            label: photoOptions[_selectedPhoto]!,
            onRemove: () => _updateFilters(() => _selectedPhoto = _all),
          ),
        if (_selectedScientificName != _all)
          (
            label: scientificOptions[_selectedScientificName]!,
            onRemove: () =>
                _updateFilters(() => _selectedScientificName = _all),
          ),
        if (_selectedRegistrationPeriod != _all)
          (
            label: periodOptions[_selectedRegistrationPeriod]!,
            onRemove: () => _selectRegistrationPeriod(_all),
          ),
      ],
      onClear: _clearFilters,
    );
  }

  Widget _buildResults(List<Map<String, dynamic>> filtered, int maxSightings) {
    final start = _page * _pageSize;
    final pageSpecies = filtered.skip(start).take(_pageSize).toList();
    final pagination = _LocalPagination(
      count: filtered.length,
      pageSize: _pageSize,
      page: _page,
      onPageChanged: (page) => setState(() => _page = page),
    );

    if (!_showTable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelGrid(
            minItemWidth: 250,
            maxColumns: 6,
            children: [
              for (final item in pageSpecies)
                _SpeciesCard(
                  key: ValueKey(item['id']),
                  species: item,
                  onDetails: () => _showSpeciesDetails(context, item),
                  onEdit: () => widget.onEdit(item),
                  onDelete: () => widget.onDelete(item),
                ),
            ],
          ),
          const SizedBox(height: 14),
          pagination,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        return Container(
          decoration: AppTheme.cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (isWide)
                _SpeciesTableHeader(
                  sort: _sort,
                  ascending: _sortAscending,
                  onSort: _sortByColumn,
                ),
              for (final (index, item) in pageSpecies.indexed) ...[
                if (index > 0) Divider(height: 1, color: AppColors.divider),
                _SpeciesAdminRow(
                  key: ValueKey(item['id']),
                  species: item,
                  isWide: isWide,
                  maxSightingCount: maxSightings,
                  onDetails: () => _showSpeciesDetails(context, item),
                  onEdit: () => widget.onEdit(item),
                  onDelete: () => widget.onDelete(item),
                ),
              ],
              pagination,
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSpeciesDetails(
    BuildContext context,
    Map<String, dynamic> species,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                species['name_common']?.toString() ?? 'Detalle de especie',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.pop(dialogContext),
              icon: Icon(Icons.close, color: AppColors.textSecondary),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if ((species['image_url']?.toString() ?? '').isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DetectionThumbnail(
                      imagePath: species['image_url']?.toString(),
                      size: 220,
                      fullWidth: true,
                      bucketName: 'species-images',
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    _SpeciesDetailField(
                      label: 'Nombre científico',
                      value:
                          species['name_scientific']?.toString() ??
                          'Sin nombre científico',
                    ),
                    _SpeciesDetailField(
                      label: 'Hábitat',
                      value:
                          species['habitat']?.toString() ??
                          'Hábitat no especificado',
                    ),
                    _SpeciesDetailField(
                      label: 'ID',
                      value: species['id']?.toString() ?? '-',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Descripción',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  species['description']?.toString().trim().isNotEmpty == true
                      ? species['description'].toString()
                      : 'Sin descripción registrada.',
                  style: TextStyle(color: AppColors.textPrimary, height: 1.45),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              widget.onDelete(species);
            },
            icon: Icon(Icons.delete_outline, color: AppColors.error),
            label: Text('Eliminar', style: TextStyle(color: AppColors.error)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              widget.onEdit(species);
            },
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Modificar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: widget.speciesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return _ErrorState(
            message: 'No se pudo cargar el catálogo de especies.',
            onRetry: widget.onRetry,
          );
        }
        final allSpecies = snapshot.data ?? const <Map<String, dynamic>>[];
        final habitatOptions = <String, String>{};
        for (final species in allSpecies) {
          final habitat = species['habitat']?.toString().trim() ?? '';
          if (habitat.isNotEmpty) {
            habitatOptions.putIfAbsent(habitat.toLowerCase(), () => habitat);
          }
        }
        if (_selectedHabitat != _all && _selectedHabitat != _missing) {
          habitatOptions.putIfAbsent(_selectedHabitat, () => _selectedHabitat);
        }
        final sortedHabitats = habitatOptions.entries.toList()
          ..sort(
            (a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()),
          );
        final orderedHabitatOptions = Map.fromEntries(sortedHabitats);
        final filtered = _sortSpecies(_filterSpecies(allSpecies));

        final pageCount = (filtered.length / _pageSize).ceil();
        if (pageCount > 0 && _page >= pageCount) _page = pageCount - 1;
        if (pageCount == 0) _page = 0;
        final maxSightings = filtered.fold<int>(0, (maximum, species) {
          final count = _sightings(species);
          return count > maximum ? count : maximum;
        });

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
                  title: 'Especies',
                  subtitle: 'Catálogo que consulta la aplicación móvil',
                  actions: [
                    PanelChartsToggle(
                      visible: _showCharts,
                      onPressed: () =>
                          setState(() => _showCharts = !_showCharts),
                    ),
                    IconButton(
                      tooltip: 'Actualizar catálogo',
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                    ),
                    FilledButton.icon(
                      onPressed: widget.onCreate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nueva especie'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 44),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSummary(allSpecies),
                const SizedBox(height: 14),
                _buildToolbar(
                  filtered,
                  allSpecies.length,
                  orderedHabitatOptions,
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  SizedBox(
                    height: 220,
                    child: _EmptyState(
                      icon: allSpecies.isEmpty
                          ? Icons.pets_outlined
                          : Icons.search_off_outlined,
                      message: allSpecies.isEmpty
                          ? 'No hay especies. Crea la primera para iniciar el catálogo.'
                          : 'No hay especies que coincidan con la búsqueda.',
                    ),
                  )
                else
                  _buildResults(filtered, maxSightings),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Ficha del catálogo con foto.
class _SpeciesCard extends StatelessWidget {
  final Map<String, dynamic> species;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SpeciesCard({
    super.key,
    required this.species,
    required this.onDetails,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scientificName = species['name_scientific']?.toString().trim() ?? '';
    final habitat = species['habitat']?.toString().trim() ?? '';
    final sightings = (species['sightings_count'] as num?)?.toInt() ?? 0;

    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: AppColors.divider),
      ),
      child: InkWell(
        onTap: onDetails,
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetectionThumbnail(
                imagePath: species['image_url']?.toString(),
                size: 150,
                fullWidth: true,
                bucketName: 'species-images',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      species['name_common']?.toString() ?? 'Sin nombre',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      scientificName.isEmpty
                          ? 'Sin nombre científico'
                          : scientificName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: Text(
                        habitat.isEmpty ? 'Hábitat no especificado' : habitat,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStyle(),
                      ),
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            sightings == 1
                                ? '1 avistamiento'
                                : '$sightings avistamientos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _SpeciesActions(onEdit: onEdit, onDelete: onDelete),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeciesActions extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SpeciesActions({required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Editar especie',
          onPressed: onEdit,
          visualDensity: VisualDensity.compact,
          color: AppColors.textSecondary,
          icon: const Icon(Icons.edit_outlined, size: 18),
        ),
        IconButton(
          tooltip: 'Eliminar especie',
          onPressed: onDelete,
          visualDensity: VisualDensity.compact,
          color: AppColors.error,
          icon: const Icon(Icons.delete_outline, size: 18),
        ),
      ],
    );
  }
}

class _SpeciesTableHeader extends StatelessWidget {
  final _SpeciesSort sort;
  final bool ascending;
  final ValueChanged<_SpeciesSort> onSort;

  const _SpeciesTableHeader({
    required this.sort,
    required this.ascending,
    required this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    Widget header(String label, _SpeciesSort column) => PanelSortHeader(
      label: label,
      active: sort == column,
      ascending: ascending,
      onTap: () => onSort(column),
    );
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: AppColors.surfaceElevated,
      child: Row(
        children: [
          const SizedBox(width: 60),
          Expanded(flex: 3, child: header('Especie', _SpeciesSort.name)),
          const Expanded(flex: 4, child: _TableHeaderLabel('Hábitat')),
          SizedBox(
            width: 150,
            child: header('Avistamientos', _SpeciesSort.sightings),
          ),
          SizedBox(width: 140, child: header('Registro', _SpeciesSort.created)),
          const SizedBox(width: 84, child: _TableHeaderLabel('Acciones')),
        ],
      ),
    );
  }
}

class _SpeciesAdminRow extends StatelessWidget {
  final Map<String, dynamic> species;
  final bool isWide;
  final int maxSightingCount;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SpeciesAdminRow({
    super.key,
    required this.species,
    required this.isWide,
    required this.maxSightingCount,
    required this.onDetails,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final commonName = species['name_common']?.toString() ?? 'Sin nombre';
    final scientificName = species['name_scientific']?.toString() ?? '';
    final habitat = species['habitat']?.toString() ?? 'Hábitat no especificado';
    final createdAt = _formatDate(species['created_at']?.toString());
    final sightingCount = (species['sightings_count'] as num?)?.toInt() ?? 0;

    return InkWell(
      onTap: onDetails,
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            DetectionThumbnail(
              imagePath: species['image_url']?.toString(),
              size: 46,
              bucketName: 'species-images',
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    commonName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (scientificName.isNotEmpty)
                    Text(
                      scientificName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  if (!isWide)
                    Text(
                      '$sightingCount avistamientos · $habitat',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyStyle(),
                    ),
                ],
              ),
            ),
            if (isWide) ...[
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Text(
                    habitat,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStyle(),
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '$sightingCount',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 90,
                      child: LinearProgressIndicator(
                        value: maxSightingCount == 0
                            ? 0
                            : (sightingCount / maxSightingCount)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                        color: AppColors.primary,
                        backgroundColor: AppColors.primaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 140,
                child: Text(
                  createdAt,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(),
                ),
              ),
            ],
            SizedBox(
              width: 84,
              child: _SpeciesActions(onEdit: onEdit, onDelete: onDelete),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeciesDetailField extends StatelessWidget {
  final String label;
  final String value;

  const _SpeciesDetailField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

String _formatSpeciesFilterDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
