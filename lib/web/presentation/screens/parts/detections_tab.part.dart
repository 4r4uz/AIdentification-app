part of '../admin_dashboard_screen.dart';

class _ActionIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _ActionIconButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 17, color: color),
          ),
        ),
      ),
    );
  }
}

class _DetectionsTab extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> detectionsFuture;
  final ValueChanged<Map<String, dynamic>> onViewDetail;
  final ValueChanged<int> onDelete;
  final VoidCallback onRetry;

  const _DetectionsTab({
    required this.detectionsFuture,
    required this.onViewDetail,
    required this.onDelete,
    required this.onRetry,
  });

  @override
  State<_DetectionsTab> createState() => _DetectionsTabState();
}

class _DetectionsTabState extends State<_DetectionsTab> {
  static const int _pageSize = 20;
  static const String _all = 'all';
  static const String _withoutValue = 'without_value';

  String _searchQuery = '';
  String _selectedSpecies = _all;
  String _selectedExplorer = _all;
  String _selectedHabitat = _all;
  String _selectedZone = _all;
  String _selectedDatePreset = _all;
  String _selectedSeason = _all;
  String _selectedConfidence = _all;
  String _selectedEvidence = _all;
  DateTimeRange? _customDateRange;
  int _page = 0;
  bool _filtersExpanded = false;
  Key _searchFieldKey = UniqueKey();
  final ScrollController _scrollController = ScrollController();
  late Future<List<ChileRegion>> _regionsFuture;

  @override
  void initState() {
    super.initState();
    _regionsFuture = ChileRegion.loadAll();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _exportToCSV(List<Map<String, dynamic>> detections) {
    CsvExporter.exportDetections(detections);
  }

  void _updateFilters(VoidCallback update) {
    setState(() {
      update();
      _page = 0;
    });
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _selectedSpecies = _all;
      _selectedExplorer = _all;
      _selectedHabitat = _all;
      _selectedZone = _all;
      _selectedDatePreset = _all;
      _selectedSeason = _all;
      _selectedConfidence = _all;
      _selectedEvidence = _all;
      _customDateRange = null;
      _searchFieldKey = UniqueKey();
      _page = 0;
    });
  }

  Future<void> _selectDatePreset(String? preset) async {
    if (preset == null) return;
    if (preset != 'custom') {
      _updateFilters(() {
        _selectedDatePreset = preset;
        _customDateRange = null;
      });
      return;
    }

    final today = DateTime.now();
    final defaultStart = DateTime(today.year, today.month, today.day - 6);
    final todayStart = _filterStartOfDay(today);
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1970),
      lastDate: todayStart,
      initialDateRange:
          _customDateRange ??
          DateTimeRange(start: defaultStart, end: todayStart),
      helpText: 'Selecciona el período de avistamientos',
    );
    if (!mounted || selectedRange == null) return;

    _updateFilters(() {
      _selectedDatePreset = 'custom';
      _customDateRange = selectedRange;
    });
  }

  DateTimeRange? _dateBounds() {
    final today = DateTime.now();
    final end = _filterEndOfDay(today);
    final dayCount = switch (_selectedDatePreset) {
      '7' => 7,
      '30' => 30,
      '90' => 90,
      _ => null,
    };

    if (dayCount != null) {
      return DateTimeRange(
        start: DateTime(today.year, today.month, today.day - dayCount + 1),
        end: end,
      );
    }
    if (_selectedDatePreset == 'custom' && _customDateRange != null) {
      return DateTimeRange(
        start: _filterStartOfDay(_customDateRange!.start),
        end: _filterEndOfDay(_customDateRange!.end),
      );
    }
    return null;
  }

  List<Map<String, dynamic>> _filterDetections(
    List<Map<String, dynamic>> detections,
    List<ChileRegion> regions,
  ) {
    final dateBounds = _dateBounds();
    return detections.where((detection) {
      final species = detection['species'] as Map<String, dynamic>?;
      final profile = detection['profiles'] as Map<String, dynamic>?;
      final speciesId = detection['species_id']?.toString() ?? _withoutValue;
      final userId = detection['user_id']?.toString() ?? _withoutValue;
      final habitat = species?['habitat']?.toString().trim();
      final habitatValue = habitat == null || habitat.isEmpty
          ? _withoutValue
          : habitat;

      if (_selectedSpecies != _all && speciesId != _selectedSpecies) {
        return false;
      }
      if (_selectedExplorer != _all && userId != _selectedExplorer) {
        return false;
      }
      if (_selectedHabitat != _all && habitatValue != _selectedHabitat) {
        return false;
      }

      final latitude = detection['location_lat'];
      final longitude = detection['location_lng'];
      final hasGps =
          latitude is num &&
          longitude is num &&
          latitude.toDouble().isFinite &&
          longitude.toDouble().isFinite;
      if (_selectedZone == 'no_gps' && hasGps) return false;

      ChileRegion? detectionRegion;
      if (hasGps && (_selectedZone != _all || _searchQuery.isNotEmpty)) {
        detectionRegion = findChileRegionContaining(
          LatLng(latitude.toDouble(), longitude.toDouble()),
          regions,
        );
      }
      if (_selectedZone == 'outside_map' &&
          (!hasGps || detectionRegion != null)) {
        return false;
      }
      if (_selectedZone != _all &&
          _selectedZone != 'no_gps' &&
          _selectedZone != 'outside_map' &&
          detectionRegion?.name != _selectedZone) {
        return false;
      }

      final imagePath = detection['image_path']?.toString().trim() ?? '';
      final hasPhoto = imagePath.isNotEmpty;
      if (_selectedEvidence == 'with_photo' && !hasPhoto) return false;
      if (_selectedEvidence == 'without_photo' && hasPhoto) return false;

      final rawConfidence = detection['confidence'];
      final confidence = _normalizeConfidence(rawConfidence);
      if (_selectedConfidence == 'high' &&
          (rawConfidence == null || confidence < 70)) {
        return false;
      }
      if (_selectedConfidence == 'medium' &&
          (rawConfidence == null || confidence < 40 || confidence >= 70)) {
        return false;
      }
      if (_selectedConfidence == 'low' &&
          (rawConfidence == null || confidence >= 40)) {
        return false;
      }
      if (_selectedConfidence == 'unavailable' && rawConfidence != null) {
        return false;
      }

      DateTime? observedAt;
      final rawDate = detection['created_at']?.toString();
      if (rawDate != null) {
        try {
          observedAt = DateTime.parse(rawDate).toLocal();
        } on FormatException {
          observedAt = null;
        }
      }
      if (dateBounds != null &&
          (observedAt == null ||
              observedAt.isBefore(dateBounds.start) ||
              observedAt.isAfter(dateBounds.end))) {
        return false;
      }
      if (_selectedSeason != _all &&
          (observedAt == null ||
              _seasonForMonth(observedAt.month) != _selectedSeason)) {
        return false;
      }

      final commonName = species?['name_common']?.toString() ?? '';
      final scientificName = species?['name_scientific']?.toString() ?? '';
      final username = profile?['username']?.toString() ?? '';
      final regionName = detectionRegion?.name ?? '';
      final searchableText = [
        commonName,
        scientificName,
        username,
        habitatValue == _withoutValue ? '' : habitatValue,
        regionName,
        latitude?.toString() ?? '',
        longitude?.toString() ?? '',
      ].join(' ').toLowerCase();
      return _searchQuery.isEmpty || searchableText.contains(_searchQuery);
    }).toList();
  }

  String _seasonForMonth(int month) {
    if (month == 12 || month <= 2) return 'summer';
    if (month <= 5) return 'autumn';
    if (month <= 8) return 'winter';
    return 'spring';
  }

  List<DropdownMenuItem<String>> _dropdownItems(
    String allLabel,
    Map<String, String> options,
  ) {
    final sortedOptions = options.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return [
      DropdownMenuItem(value: _all, child: Text(allLabel)),
      ...sortedOptions.map(
        (entry) => DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        ),
      ),
    ];
  }

  Widget _filterDropdown({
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

  Widget _buildFilters(
    List<Map<String, dynamic>> detections,
    List<ChileRegion> regions,
  ) {
    final speciesOptions = <String, String>{};
    final explorerOptions = <String, String>{};
    final habitatOptions = <String, String>{};

    for (final detection in detections) {
      final species = detection['species'] as Map<String, dynamic>?;
      final profile = detection['profiles'] as Map<String, dynamic>?;
      final speciesId = detection['species_id']?.toString() ?? _withoutValue;
      final speciesName =
          species?['name_common']?.toString().trim() ?? 'Sin clasificar';
      speciesOptions[speciesId] = speciesName.isEmpty
          ? 'Sin clasificar'
          : speciesName;

      final userId = detection['user_id']?.toString() ?? _withoutValue;
      final username = profile?['username']?.toString().trim() ?? 'Anónimo';
      explorerOptions[userId] = username.isEmpty ? 'Anónimo' : username;

      final habitat = species?['habitat']?.toString().trim();
      habitatOptions[habitat == null || habitat.isEmpty
          ? _withoutValue
          : habitat] = habitat == null || habitat.isEmpty
          ? 'No especificado'
          : habitat;
    }

    final zoneOptions = <String, String>{
      'no_gps': 'Sin ubicación GPS',
      'outside_map': 'Fuera de zonas cartografiadas',
      for (final region in regions) region.name: region.name,
    };
    final activeFilters = <String>[];
    if (_selectedSpecies != _all) {
      activeFilters.add(speciesOptions[_selectedSpecies] ?? 'Especie');
    }
    if (_selectedExplorer != _all) {
      activeFilters.add(explorerOptions[_selectedExplorer] ?? 'Explorador');
    }
    if (_selectedHabitat != _all) {
      activeFilters.add(habitatOptions[_selectedHabitat] ?? 'Hábitat');
    }
    if (_selectedZone != _all) {
      activeFilters.add(zoneOptions[_selectedZone] ?? _selectedZone);
    }
    if (_selectedDatePreset != _all) {
      final customRange = _customDateRange;
      activeFilters.add(
        _selectedDatePreset == 'custom'
            ? customRange == null
                  ? 'Rango personalizado'
                  : '${_formatFilterDate(customRange.start)} – ${_formatFilterDate(customRange.end)}'
            : 'Últimos $_selectedDatePreset días',
      );
    }
    if (_selectedSeason != _all) {
      activeFilters.add(_seasonLabel(_selectedSeason));
    }
    if (_selectedConfidence != _all) {
      activeFilters.add(_confidenceLabel(_selectedConfidence));
    }
    if (_selectedEvidence != _all) {
      activeFilters.add(
        _selectedEvidence == 'with_photo' ? 'Con foto' : 'Sin foto',
      );
    }
    if (_searchQuery.isNotEmpty) activeFilters.add('Búsqueda: $_searchQuery');

    final filters = <Widget>[
      _filterDropdown(
        label: 'Especie',
        value: _selectedSpecies,
        items: _dropdownItems('Todas las especies', speciesOptions),
        onChanged: (value) =>
            _updateFilters(() => _selectedSpecies = value ?? _all),
      ),
      _filterDropdown(
        label: 'Explorador',
        value: _selectedExplorer,
        items: _dropdownItems('Todos', explorerOptions),
        onChanged: (value) =>
            _updateFilters(() => _selectedExplorer = value ?? _all),
      ),
      _filterDropdown(
        label: 'Zona exacta del mapa',
        value: _selectedZone,
        items: _dropdownItems('Todas las zonas', zoneOptions),
        onChanged: (value) =>
            _updateFilters(() => _selectedZone = value ?? _all),
      ),
      _filterDropdown(
        label: 'Fecha',
        value: _selectedDatePreset,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Cualquier fecha')),
          DropdownMenuItem(value: '7', child: Text('Últimos 7 días')),
          DropdownMenuItem(value: '30', child: Text('Últimos 30 días')),
          DropdownMenuItem(value: '90', child: Text('Últimos 90 días')),
          DropdownMenuItem(value: 'custom', child: Text('Rango personalizado')),
        ],
        onChanged: _selectDatePreset,
      ),
      _filterDropdown(
        label: 'Hábitat',
        value: _selectedHabitat,
        items: _dropdownItems('Todos los hábitats', habitatOptions),
        onChanged: (value) =>
            _updateFilters(() => _selectedHabitat = value ?? _all),
      ),
      _filterDropdown(
        label: 'Temporada',
        value: _selectedSeason,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Todas')),
          DropdownMenuItem(value: 'summer', child: Text('Verano')),
          DropdownMenuItem(value: 'autumn', child: Text('Otoño')),
          DropdownMenuItem(value: 'winter', child: Text('Invierno')),
          DropdownMenuItem(value: 'spring', child: Text('Primavera')),
        ],
        onChanged: (value) =>
            _updateFilters(() => _selectedSeason = value ?? _all),
      ),
      _filterDropdown(
        label: 'Confianza IA',
        value: _selectedConfidence,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Cualquier nivel')),
          DropdownMenuItem(value: 'high', child: Text('Alta · 70% o más')),
          DropdownMenuItem(value: 'medium', child: Text('Media · 40–69%')),
          DropdownMenuItem(value: 'low', child: Text('Baja · menos de 40%')),
          DropdownMenuItem(value: 'unavailable', child: Text('Sin dato')),
        ],
        onChanged: (value) =>
            _updateFilters(() => _selectedConfidence = value ?? _all),
      ),
      _filterDropdown(
        label: 'Evidencia',
        value: _selectedEvidence,
        items: const [
          DropdownMenuItem(value: _all, child: Text('Todas')),
          DropdownMenuItem(value: 'with_photo', child: Text('Con foto')),
          DropdownMenuItem(value: 'without_photo', child: Text('Sin foto')),
        ],
        onChanged: (value) =>
            _updateFilters(() => _selectedEvidence = value ?? _all),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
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
                  Icon(Icons.tune_rounded, color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Filtros de avistamientos',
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
              TextButton.icon(
                onPressed: activeFilters.isEmpty ? null : _clearFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 17),
                label: const Text('Limpiar filtros'),
              ),
              TextButton.icon(
                onPressed: () =>
                    setState(() => _filtersExpanded = !_filtersExpanded),
                icon: Icon(
                  _filtersExpanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(
                  _filtersExpanded ? 'Ocultar filtros' : 'Mostrar filtros',
                ),
              ),
            ],
          ),
          if (_filtersExpanded) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columnCount = constraints.maxWidth >= 1200
                    ? 4
                    : constraints.maxWidth >= 860
                    ? 3
                    : constraints.maxWidth >= 540
                    ? 2
                    : 1;
                const spacing = 10.0;
                final itemWidth =
                    (constraints.maxWidth - spacing * (columnCount - 1)) /
                    columnCount;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: filters
                      .map(
                        (filter) => SizedBox(
                          width: itemWidth,
                          height: 66,
                          child: filter,
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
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

  String _seasonLabel(String season) => switch (season) {
    'summer' => 'Verano',
    'autumn' => 'Otoño',
    'winter' => 'Invierno',
    'spring' => 'Primavera',
    _ => season,
  };

  String _confidenceLabel(String confidence) => switch (confidence) {
    'high' => 'Confianza alta',
    'medium' => 'Confianza media',
    'low' => 'Confianza baja',
    'unavailable' => 'Confianza sin dato',
    _ => confidence,
  };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: widget.detectionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return _ErrorState(
            message: 'No se pudieron cargar las detecciones.',
            onRetry: widget.onRetry,
          );
        }
        final allDetections = snapshot.data ?? [];
        if (allDetections.isEmpty) {
          return const _EmptyState(
            icon: Icons.travel_explore_outlined,
            message: 'No hay detecciones registradas todavía.',
          );
        }

        return FutureBuilder<List<ChileRegion>>(
          future: _regionsFuture,
          builder: (context, regionSnapshot) {
            if (regionSnapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }
            if (regionSnapshot.hasError) {
              return _ErrorState(
                message: 'No se pudieron cargar las zonas geográficas.',
                onRetry: () =>
                    setState(() => _regionsFuture = ChileRegion.loadAll()),
              );
            }

            final regions = regionSnapshot.data ?? const <ChileRegion>[];
            final filtered = _filterDetections(allDetections, regions);
            return _buildResults(context, allDetections, filtered, regions);
          },
        );
      },
    );
  }

  Widget _buildResults(
    BuildContext context,
    List<Map<String, dynamic>> allDetections,
    List<Map<String, dynamic>> filtered,
    List<ChileRegion> regions,
  ) {
    final pageCount = (filtered.length / _pageSize).ceil();
    if (pageCount > 0 && _page >= pageCount) _page = pageCount - 1;
    if (pageCount == 0) _page = 0;
    final start = _page * _pageSize;
    final end = start + _pageSize < filtered.length
        ? start + _pageSize
        : filtered.length;
    final pageDetections = filtered.sublist(start, end);

    final exportButton = ElevatedButton.icon(
      onPressed: filtered.isEmpty ? null : () => _exportToCSV(filtered),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      icon: const Icon(Icons.download_rounded, size: 18),
      label: const Text('Exportar filtrados'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final filterBar = FilterBar(
              key: _searchFieldKey,
              searchHint: 'Buscar especie, explorador, hábitat o coordenadas',
              onSearchChanged: (query) => _updateFilters(
                () => _searchQuery = query.toLowerCase().trim(),
              ),
              totalCount: filtered.length,
            );
            if (constraints.maxWidth < 700) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [filterBar, const SizedBox(height: 10), exportButton],
              );
            }
            return Row(
              children: [
                Expanded(child: filterBar),
                const SizedBox(width: 12),
                exportButton,
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        _buildFilters(allDetections, regions),
        const SizedBox(height: 12),
        Expanded(
          child: filtered.isEmpty
              ? const _EmptyState(
                  icon: Icons.search_off_outlined,
                  message:
                      'No hay avistamientos que coincidan con los filtros.',
                )
              : Container(
                  width: double.infinity,
                  decoration: AppTheme.cardDecoration(),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    child: Column(
                      children: [
                        if (MediaQuery.sizeOf(context).width >= 900)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              border: Border(
                                bottom: BorderSide(
                                  color: AppColors.divider,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: const Row(
                              children: [
                                SizedBox(
                                  width: 64,
                                  child: _TableHeaderLabel('FOTO'),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: _TableHeaderLabel('ESPECIE'),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: _TableHeaderLabel('HÁBITAT'),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: _TableHeaderLabel('EXPLORADOR'),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: _TableHeaderLabel('CONFIANZA'),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: _TableHeaderLabel('UBICACIÓN'),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: _TableHeaderLabel('FECHA Y HORA'),
                                ),
                                SizedBox(
                                  width: 96,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: _TableHeaderLabel('ACCIONES'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: Scrollbar(
                            controller: _scrollController,
                            thumbVisibility: true,
                            thickness: 6,
                            radius: const Radius.circular(4),
                            interactive: true,
                            child: ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.only(right: 10),
                              itemCount: pageDetections.length,
                              separatorBuilder: (_, _) => Divider(
                                color: AppColors.divider.withValues(
                                  alpha: 0.45,
                                ),
                                height: 1,
                              ),
                              itemBuilder: (context, index) {
                                final detection = pageDetections[index];
                                return _ModernDetectionRow(
                                  detection: detection,
                                  onViewDetail: () =>
                                      widget.onViewDetail(detection),
                                  onDelete: () {
                                    final id = (detection['id'] as num?)
                                        ?.toInt();
                                    if (id != null) widget.onDelete(id);
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                        _LocalPagination(
                          count: filtered.length,
                          pageSize: _pageSize,
                          page: _page,
                          onPageChanged: (page) => setState(() => _page = page),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

DateTime _filterStartOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

DateTime _filterEndOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day, 23, 59, 59, 999, 999);

String _formatFilterDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class _TableHeaderLabel extends StatelessWidget {
  final String text;
  const _TableHeaderLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _ModernDetectionRow extends StatefulWidget {
  final Map<String, dynamic> detection;
  final VoidCallback onViewDetail;
  final VoidCallback onDelete;

  const _ModernDetectionRow({
    required this.detection,
    required this.onViewDetail,
    required this.onDelete,
  });

  @override
  State<_ModernDetectionRow> createState() => _ModernDetectionRowState();
}

class _ModernDetectionRowState extends State<_ModernDetectionRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final detection = widget.detection;
    final species = detection['species'] as Map<String, dynamic>?;
    final profile = detection['profiles'] as Map<String, dynamic>?;

    final id = detection['id'];
    final commonName = species?['name_common']?.toString() ?? 'Sin clasificar';
    final scientificName = species?['name_scientific']?.toString() ?? '';
    final username = profile?['username']?.toString() ?? 'Anónimo';
    final avatarUrl = profile?['avatar_url']?.toString();
    final confidence = _normalizeConfidence(detection['confidence']);
    final createdAt = _formatDate(detection['created_at']?.toString());

    final lat = detection['location_lat'] as num?;
    final lng = detection['location_lng'] as num?;
    final hasGps = lat != null && lng != null;
    final coords = hasGps
        ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
        : 'No disponible';

    if (MediaQuery.sizeOf(context).width < 900) {
      return InkWell(
        onTap: widget.onViewDetail,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              DetectionThumbnail(
                imagePath: detection['image_path']?.toString(),
                size: 42,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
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
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(username, style: AppTheme.bodyStyle()),
                        ConfidenceChip(percent: confidence),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$createdAt · $coords',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Eliminar registro',
                onPressed: widget.onDelete,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        onTap: widget.onViewDetail,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: _isHovered
              ? AppColors.surfaceElevated.withValues(alpha: 0.65)
              : Colors.transparent,
          child: Row(
            children: [
              // 1. Miniatura con borde sutil
              SizedBox(
                width: 64,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isHovered
                            ? AppColors.primary.withValues(alpha: 0.5)
                            : AppColors.divider,
                      ),
                    ),
                    child: DetectionThumbnail(
                      imagePath: detection['image_path']?.toString(),
                      size: 46,
                    ),
                  ),
                ),
              ),

              // 2. Especie + Nombre científico + ID
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              commonName,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (id != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '#$id',
                              style: TextStyle(
                                color: AppColors.textSecondary.withValues(
                                  alpha: 0.6,
                                ),
                                fontSize: 11,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        scientificName.isNotEmpty
                            ? scientificName
                            : 'Especie registrada',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Hábitat
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    species?['habitat']?.toString() ??
                        'Hábitat no especificado',
                    style: AppTheme.bodyStyle(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),

              // 4. Usuario con Avatar
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    ProfileAvatar(
                      name: username,
                      avatarUrl: avatarUrl,
                      radius: 13,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        username,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // 5. Confianza IA
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConfidenceChip(percent: confidence),
                ),
              ),

              // 6. Ubicación GPS en contenedor tipo píldora
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.divider.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          hasGps
                              ? Icons.my_location_rounded
                              : Icons.location_off_outlined,
                          size: 13,
                          color: hasGps
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            coords,
                            style: TextStyle(
                              color: hasGps
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontSize: 12,
                              fontFamily: hasGps ? 'monospace' : null,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 7. Fecha y Hora
              Expanded(
                flex: 2,
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        createdAt,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // 8. Botones de Acción estilizados
              SizedBox(
                width: 96,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _ActionIconButton(
                      icon: Icons.visibility_outlined,
                      tooltip: 'Moderar / Ver detalle',
                      color: AppColors.primary,
                      onTap: widget.onViewDetail,
                    ),
                    const SizedBox(width: 8),
                    _ActionIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Eliminar registro',
                      color: AppColors.error,
                      onTap: widget.onDelete,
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
