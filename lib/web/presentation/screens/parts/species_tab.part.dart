part of '../admin_dashboard_screen.dart';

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
  int _page = 0;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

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

  Future<void> _selectRegistrationPeriod(String? period) async {
    if (period == null) return;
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

  Widget _buildSummaryCards(List<Map<String, dynamic>> species) {
    final withoutPhoto = species.where((item) {
      return item['image_url']?.toString().trim().isNotEmpty != true;
    }).length;
    final withoutScientificName = species.where((item) {
      return item['name_scientific']?.toString().trim().isNotEmpty != true;
    }).length;
    final totalSightings = species.fold<int>(
      0,
      (total, item) =>
          total + ((item['sightings_count'] as num?)?.toInt() ?? 0),
    );

    final cards = <Widget>[
      _SpeciesSummaryCard(value: '${species.length}', label: 'Total'),
      _SpeciesSummaryCard(value: '$withoutPhoto', label: 'Sin imagen'),
      _SpeciesSummaryCard(
        value: '$withoutScientificName',
        label: 'Sin nombre científico',
      ),
      _SpeciesSummaryCard(
        value: '$totalSightings',
        label: 'Avistamientos registrados',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 680
            ? 2
            : 1;
        const spacing = 10.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((card) => SizedBox(width: cardWidth, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _speciesFilterDropdown({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    final availableValues = items.map((item) => item.value).toSet();
    final safeValue = availableValues.contains(value) ? value : _all;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isExpanded: true,
          iconSize: 18,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildFilterPanel(
    List<Map<String, dynamic>> filtered,
    Map<String, String> habitatOptions,
    List<String> activeFilters,
  ) {
    final fields = <Widget>[
      _speciesFilterDropdown(
        label: 'Hábitat',
        value: _selectedHabitat,
        items: [
          const DropdownMenuItem(
            value: _all,
            child: Text('Todos los hábitats'),
          ),
          ...habitatOptions.entries.map(
            (entry) => DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
          ),
          const DropdownMenuItem(
            value: _missing,
            child: Text('No especificado'),
          ),
        ],
        onChanged: (value) => setState(() {
          _selectedHabitat = value ?? _all;
          _page = 0;
        }),
      ),
      _speciesFilterDropdown(
        label: 'Avistamientos',
        value: _selectedSightingStatus,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Todos')),
          DropdownMenuItem(
            value: 'with_sightings',
            child: Text('Con registros'),
          ),
          DropdownMenuItem(
            value: 'without_sightings',
            child: Text('Sin registros'),
          ),
        ],
        onChanged: (value) => setState(() {
          _selectedSightingStatus = value ?? _all;
          _page = 0;
        }),
      ),
      _speciesFilterDropdown(
        label: 'Imagen',
        value: _selectedPhoto,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Con y sin imagen')),
          DropdownMenuItem(value: 'with_photo', child: Text('Con imagen')),
          DropdownMenuItem(value: 'without_photo', child: Text('Sin imagen')),
        ],
        onChanged: (value) => setState(() {
          _selectedPhoto = value ?? _all;
          _page = 0;
        }),
      ),
      _speciesFilterDropdown(
        label: 'Nombre científico',
        value: _selectedScientificName,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Todos')),
          DropdownMenuItem(
            value: 'with_name',
            child: Text('Con nombre científico'),
          ),
          DropdownMenuItem(
            value: 'without_name',
            child: Text('Sin nombre científico'),
          ),
        ],
        onChanged: (value) => setState(() {
          _selectedScientificName = value ?? _all;
          _page = 0;
        }),
      ),
      _speciesFilterDropdown(
        label: 'Fecha de registro',
        value: _selectedRegistrationPeriod,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Cualquier fecha')),
          DropdownMenuItem(value: '30', child: Text('Últimos 30 días')),
          DropdownMenuItem(value: '90', child: Text('Últimos 90 días')),
          DropdownMenuItem(value: 'custom', child: Text('Rango personalizado')),
        ],
        onChanged: _selectRegistrationPeriod,
      ),
    ];

    final searchField = TextField(
      controller: _searchController,
      onChanged: (query) => setState(() {
        _searchQuery = query.trim().toLowerCase();
        _page = 0;
      }),
      decoration: const InputDecoration(
        hintText: 'Buscar por nombre, hábitat, descripción o nombre científico',
        prefixIcon: Icon(Icons.search_rounded),
        isDense: true,
      ),
    );
    final exportButton = OutlinedButton.icon(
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
      icon: const Icon(Icons.download_outlined, size: 18),
      label: const Text('Exportar'),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Filtros del catálogo',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${activeFilters.length} activos',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: activeFilters.isEmpty ? null : _clearFilters,
                child: const Text('Limpiar filtros'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 720) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${filtered.length} resultados',
                            style: AppTheme.bodyStyle(),
                          ),
                        ),
                        exportButton,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 12),
                  Text(
                    '${filtered.length} resultados',
                    style: AppTheme.bodyStyle(),
                  ),
                  const SizedBox(width: 8),
                  exportButton,
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1400
                  ? 5
                  : constraints.maxWidth >= 860
                  ? 3
                  : constraints.maxWidth >= 540
                  ? 2
                  : 1;
              const spacing = 8.0;
              final fieldWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: fields
                    .map(
                      (field) =>
                          SizedBox(width: fieldWidth, height: 68, child: field),
                    )
                    .toList(),
              );
            },
          ),
          if (activeFilters.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: activeFilters
                  .map(
                    (label) => Chip(
                      label: Text(label),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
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
                      bucketName: 'species',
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
        final filtered = _filterSpecies(allSpecies);

        final activeFilters = <String>[];
        if (_searchQuery.isNotEmpty) {
          activeFilters.add('Búsqueda: $_searchQuery');
        }
        if (_selectedHabitat != _all) {
          activeFilters.add(
            _selectedHabitat == _missing
                ? 'Hábitat no especificado'
                : orderedHabitatOptions[_selectedHabitat] ?? 'Hábitat',
          );
        }
        if (_selectedPhoto != _all) {
          activeFilters.add(
            _selectedPhoto == 'with_photo' ? 'Con imagen' : 'Sin imagen',
          );
        }
        if (_selectedScientificName != _all) {
          activeFilters.add(
            _selectedScientificName == 'with_name'
                ? 'Con nombre científico'
                : 'Sin nombre científico',
          );
        }
        if (_selectedSightingStatus != _all) {
          activeFilters.add(
            _selectedSightingStatus == 'with_sightings'
                ? 'Con avistamientos'
                : 'Sin avistamientos',
          );
        }
        if (_selectedRegistrationPeriod != _all) {
          final range = _customRegistrationRange;
          activeFilters.add(
            _selectedRegistrationPeriod == 'custom' && range != null
                ? '${_formatSpeciesFilterDate(range.start)} – ${_formatSpeciesFilterDate(range.end)}'
                : 'Últimos $_selectedRegistrationPeriod días',
          );
        }

        final pageCount = (filtered.length / _pageSize).ceil();
        if (pageCount > 0 && _page >= pageCount) _page = pageCount - 1;
        if (pageCount == 0) _page = 0;
        final start = _page * _pageSize;
        final end = start + _pageSize < filtered.length
            ? start + _pageSize
            : filtered.length;
        final pageSpecies = filtered.sublist(start, end);
        final maxSightingCount = filtered.fold<int>(0, (maximum, species) {
          final count = (species['sightings_count'] as num?)?.toInt() ?? 0;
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
                LayoutBuilder(
                  builder: (context, constraints) {
                    final title = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Especies', style: AppTheme.headingStyle()),
                        const SizedBox(height: 3),
                        Text(
                          '${allSpecies.length} registradas',
                          style: AppTheme.bodyStyle(),
                        ),
                      ],
                    );
                    final actions = Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Actualizar catálogo',
                          onPressed: widget.onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                        FilledButton.icon(
                          onPressed: widget.onCreate,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Nueva especie'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    );
                    if (constraints.maxWidth < 560) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          title,
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: actions,
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: title),
                        actions,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildSummaryCards(allSpecies),
                const SizedBox(height: 12),
                _buildFilterPanel(
                  filtered,
                  orderedHabitatOptions,
                  activeFilters,
                ),
                const SizedBox(height: 12),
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
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.divider),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isWide) const _SpeciesTableHeader(),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: pageSpecies.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: AppColors.divider),
                              itemBuilder: (context, index) {
                                final item = pageSpecies[index];
                                return _SpeciesAdminRow(
                                  species: item,
                                  isWide: isWide,
                                  maxSightingCount: maxSightingCount,
                                  onDetails: () =>
                                      _showSpeciesDetails(context, item),
                                  onEdit: () => widget.onEdit(item),
                                  onDelete: () => widget.onDelete(item),
                                );
                              },
                            ),
                            _LocalPagination(
                              count: filtered.length,
                              pageSize: _pageSize,
                              page: _page,
                              onPageChanged: (page) =>
                                  setState(() => _page = page),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SpeciesTableHeader extends StatelessWidget {
  const _SpeciesTableHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      color: AppColors.surfaceElevated,
      child: Row(
        children: [
          const Expanded(flex: 4, child: _TableHeaderLabel('ESPECIE')),
          const Expanded(flex: 2, child: _TableHeaderLabel('HÁBITAT')),
          const SizedBox(width: 128, child: _TableHeaderLabel('AVISTAMIENTOS')),
          const SizedBox(width: 132, child: _TableHeaderLabel('REGISTRO')),
          const SizedBox(width: 88, child: _TableHeaderLabel('ACCIONES')),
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

    return SizedBox(
      height: isWide ? 62 : 78,
      child: Row(
        children: [
          Expanded(
            flex: isWide ? 4 : 1,
            child: InkWell(
              onTap: onDetails,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      commonName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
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
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    if (!isWide)
                      Text(
                        '$sightingCount avistamientos · $habitat · $createdAt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStyle(),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (isWide) ...[
            Expanded(
              flex: 2,
              child: Text(
                habitat,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyStyle(),
              ),
            ),
            SizedBox(
              width: 128,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$sightingCount',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: maxSightingCount == 0
                            ? 0
                            : (sightingCount / maxSightingCount)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                        minHeight: 5,
                        color: AppColors.primary,
                        backgroundColor: AppColors.surfaceElevated,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 132,
              child: Text(
                createdAt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyStyle(),
              ),
            ),
          ],
          SizedBox(
            width: isWide ? 88 : 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Editar especie',
                  onPressed: onEdit,
                  visualDensity: VisualDensity.compact,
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
            ),
          ),
        ],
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

class _SpeciesSummaryCard extends StatelessWidget {
  final String value;
  final String label;

  const _SpeciesSummaryCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

String _formatSpeciesFilterDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
