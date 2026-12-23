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

enum _DetectionSort { species, explorer, confidence, date }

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
  String _selectedHabitat = _all;
  String _selectedZone = _all;
  String _selectedDatePreset = _all;
  String _selectedSeason = _all;
  String _selectedConfidence = _all;
  String _selectedEvidence = _all;
  DateTimeRange? _customDateRange;
  int _page = 0;
  bool _showMoreFilters = false;
  _DetectionSort _sort = _DetectionSort.date;
  bool _sortAscending = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late Future<List<ChileRegion>> _regionsFuture;

  @override
  void initState() {
    super.initState();
    _regionsFuture = ChileRegion.loadAll();
  }

  @override
  void dispose() {
    _searchController.dispose();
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
      _selectedHabitat = _all;
      _selectedZone = _all;
      _selectedDatePreset = _all;
      _selectedSeason = _all;
      _selectedConfidence = _all;
      _selectedEvidence = _all;
      _customDateRange = null;
      _searchController.clear();
      _page = 0;
    });
  }

  Future<void> _selectDatePreset(String preset) async {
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
    List<ChileRegion> regions, {
    bool ignoreConfidence = false,
  }) {
    final selectedConfidence = ignoreConfidence ? _all : _selectedConfidence;
    final dateBounds = _dateBounds();
    return detections.where((detection) {
      final species = detection['species'] as Map<String, dynamic>?;
      final profile = detection['profiles'] as Map<String, dynamic>?;
      final speciesId = detection['species_id']?.toString() ?? _withoutValue;
      final habitat = species?['habitat']?.toString().trim();
      final habitatValue = habitat == null || habitat.isEmpty
          ? _withoutValue
          : habitat;

      if (_selectedSpecies != _all && speciesId != _selectedSpecies) {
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

      if (selectedConfidence != _all &&
          _confidenceLevel(detection) != selectedConfidence) {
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

  String _confidenceLevel(Map<String, dynamic> detection) {
    if (detection['confidence'] == null) return 'unavailable';
    final confidence = _normalizeConfidence(detection['confidence']);
    if (confidence >= 80) return 'high';
    if (confidence >= 60) return 'medium';
    return 'low';
  }

  void _sortBy(_DetectionSort sort) {
    _updateFilters(() {
      if (_sort == sort) {
        _sortAscending = !_sortAscending;
        return;
      }
      _sort = sort;
      // Los textos parten en la A; fecha y confianza, en el valor más alto.
      _sortAscending =
          sort == _DetectionSort.species || sort == _DetectionSort.explorer;
    });
  }

  List<Map<String, dynamic>> _sortDetections(
    List<Map<String, dynamic>> detections,
  ) {
    String text(Map<String, dynamic> item, String relation, String field) =>
        (item[relation] as Map<String, dynamic>?)?[field]
            ?.toString()
            .toLowerCase() ??
        '';
    int byDate(Map<String, dynamic> a, Map<String, dynamic> b) =>
        (a['created_at']?.toString() ?? '').compareTo(
          b['created_at']?.toString() ?? '',
        );

    return [...detections]..sort((a, b) {
      final order = switch (_sort) {
        _DetectionSort.species => text(
          a,
          'species',
          'name_common',
        ).compareTo(text(b, 'species', 'name_common')),
        _DetectionSort.explorer => text(
          a,
          'profiles',
          'username',
        ).compareTo(text(b, 'profiles', 'username')),
        _DetectionSort.confidence => _normalizeConfidence(
          a['confidence'],
        ).compareTo(_normalizeConfidence(b['confidence'])),
        _DetectionSort.date => byDate(a, b),
      };
      // Los empates muestran primero lo más reciente.
      if (order == 0) return byDate(b, a);
      return _sortAscending ? order : -order;
    });
  }

  Map<String, String> _sortedOptions(
    String allLabel,
    Map<String, String> options,
  ) {
    final sorted = options.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return {_all: allLabel, ...Map.fromEntries(sorted)};
  }

  Widget _buildToolbar(
    List<Map<String, dynamic>> detections,
    List<Map<String, dynamic>> filtered,
    List<ChileRegion> regions,
  ) {
    final speciesOptions = <String, String>{};
    final habitatOptions = <String, String>{};
    for (final detection in detections) {
      final species = detection['species'] as Map<String, dynamic>?;
      final speciesId = detection['species_id']?.toString() ?? _withoutValue;
      final speciesName = species?['name_common']?.toString().trim() ?? '';
      speciesOptions[speciesId] = speciesName.isEmpty
          ? 'Sin clasificar'
          : speciesName;

      final habitat = species?['habitat']?.toString().trim() ?? '';
      habitatOptions[habitat.isEmpty ? _withoutValue : habitat] =
          habitat.isEmpty ? 'No especificado' : habitat;
    }

    final range = _customDateRange;
    final zoneOptions = {
      _all: 'Todas las zonas',
      'no_gps': 'Sin ubicación GPS',
      'outside_map': 'Fuera de zonas cartografiadas',
      for (final region in regions) region.name: region.name,
    };
    const seasonOptions = {
      _all: 'Todas',
      'summer': 'Verano',
      'autumn': 'Otoño',
      'winter': 'Invierno',
      'spring': 'Primavera',
    };
    const evidenceOptions = {
      _all: 'Todas',
      'with_photo': 'Con foto',
      'without_photo': 'Sin foto',
    };
    final dateOptions = {
      _all: 'Cualquier fecha',
      '7': 'Últimos 7 días',
      '30': 'Últimos 30 días',
      '90': 'Últimos 90 días',
      'custom': _selectedDatePreset == 'custom' && range != null
          ? '${_formatFilterDate(range.start)} a '
                '${_formatFilterDate(range.end)}'
          : 'Elegir fechas',
    };

    final secondaryCount = [
      _selectedHabitat,
      _selectedSeason,
      _selectedEvidence,
    ].where((value) => value != _all).length;

    return PanelToolbar(
      search: PanelSearchField(
        controller: _searchController,
        hint: 'Buscar especie, explorador, hábitat, región o coordenadas',
        onChanged: (query) =>
            _updateFilters(() => _searchQuery = query.toLowerCase().trim()),
      ),
      trailing: [
        FilledButton.icon(
          onPressed: filtered.isEmpty ? null : () => _exportToCSV(filtered),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
          ),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Exportar resultados'),
        ),
      ],
      filters: [
        PanelFilter<String>(
          label: 'Especie',
          icon: Icons.pets_outlined,
          value: _selectedSpecies,
          defaultValue: _all,
          options: _sortedOptions('Todas las especies', speciesOptions),
          onChanged: (value) => _updateFilters(() => _selectedSpecies = value),
        ),
        PanelFilter<String>(
          label: 'Fecha',
          icon: Icons.calendar_month_outlined,
          value: _selectedDatePreset,
          defaultValue: _all,
          options: dateOptions,
          onChanged: _selectDatePreset,
        ),
        PanelFilter<String>(
          label: 'Zona',
          icon: Icons.location_on_outlined,
          value: _selectedZone,
          defaultValue: _all,
          options: zoneOptions,
          onChanged: (value) => _updateFilters(() => _selectedZone = value),
        ),
        PanelFilter<String>(
          label: 'Confianza IA',
          icon: Icons.auto_awesome_outlined,
          value: _selectedConfidence,
          defaultValue: _all,
          options: const {
            _all: 'Cualquier nivel',
            'high': 'Alta, 80% o más',
            'medium': 'Media, 60 a 79%',
            'low': 'Baja, menos de 60%',
            'unavailable': 'Sin dato',
          },
          onChanged: (value) =>
              _updateFilters(() => _selectedConfidence = value),
        ),
        if (_showMoreFilters) ...[
          PanelFilter<String>(
            label: 'Hábitat',
            icon: Icons.forest_outlined,
            value: _selectedHabitat,
            defaultValue: _all,
            options: _sortedOptions('Todos los hábitats', habitatOptions),
            onChanged: (value) =>
                _updateFilters(() => _selectedHabitat = value),
          ),
          PanelFilter<String>(
            label: 'Temporada',
            icon: Icons.wb_sunny_outlined,
            value: _selectedSeason,
            defaultValue: _all,
            options: seasonOptions,
            onChanged: (value) => _updateFilters(() => _selectedSeason = value),
          ),
          PanelFilter<String>(
            label: 'Evidencia',
            icon: Icons.photo_camera_outlined,
            value: _selectedEvidence,
            defaultValue: _all,
            options: evidenceOptions,
            onChanged: (value) =>
                _updateFilters(() => _selectedEvidence = value),
          ),
        ],
        SizedBox(
          height: 38,
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _showMoreFilters = !_showMoreFilters),
            icon: Icon(
              _showMoreFilters ? Icons.remove_rounded : Icons.tune_rounded,
              size: 17,
            ),
            label: Text(
              _showMoreFilters
                  ? 'Menos filtros'
                  : secondaryCount == 0
                  ? 'Más filtros'
                  : 'Más filtros ($secondaryCount)',
            ),
          ),
        ),
      ],
      resultLabel: filtered.length == detections.length
          ? '${detections.length} avistamientos'
          : '${filtered.length} de ${detections.length} avistamientos',
      activeFilters: [
        if (_searchQuery.isNotEmpty)
          (
            label: 'Búsqueda: $_searchQuery',
            onRemove: () => _updateFilters(() {
              _searchQuery = '';
              _searchController.clear();
            }),
          ),
        if (_selectedSpecies != _all)
          (
            label: speciesOptions[_selectedSpecies] ?? 'Especie',
            onRemove: () => _updateFilters(() => _selectedSpecies = _all),
          ),
        if (_selectedDatePreset != _all)
          (
            label: dateOptions[_selectedDatePreset]!,
            onRemove: () => _selectDatePreset(_all),
          ),
        if (_selectedZone != _all)
          (
            label: zoneOptions[_selectedZone] ?? _selectedZone,
            onRemove: () => _updateFilters(() => _selectedZone = _all),
          ),
        if (_selectedConfidence != _all)
          (
            label: _confidenceLabel(_selectedConfidence),
            onRemove: () => _updateFilters(() => _selectedConfidence = _all),
          ),
        if (_selectedHabitat != _all)
          (
            label: habitatOptions[_selectedHabitat] ?? 'Hábitat',
            onRemove: () => _updateFilters(() => _selectedHabitat = _all),
          ),
        if (_selectedSeason != _all)
          (
            label: seasonOptions[_selectedSeason]!,
            onRemove: () => _updateFilters(() => _selectedSeason = _all),
          ),
        if (_selectedEvidence != _all)
          (
            label: evidenceOptions[_selectedEvidence]!,
            onRemove: () => _updateFilters(() => _selectedEvidence = _all),
          ),
      ],
      onClear: _clearFilters,
      footer: _buildConfidenceSummary(detections, regions),
    );
  }

  /// Reparto por confianza. Cada nivel se puede presionar para filtrar.
  Widget _buildConfidenceSummary(
    List<Map<String, dynamic>> detections,
    List<ChileRegion> regions,
  ) {
    final counts = <String, int>{};
    for (final detection in _filterDetections(
      detections,
      regions,
      ignoreConfidence: true,
    )) {
      final level = _confidenceLevel(detection);
      counts[level] = (counts[level] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();

    final colors = {
      'high': AppColors.confidenceHigh,
      'medium': AppColors.confidenceMedium,
      'low': AppColors.confidenceLow,
      if (counts.containsKey('unavailable')) 'unavailable': AppColors.textMuted,
    };
    return PanelSegmentedBar(
      inline: true,
      segments: [
        for (final entry in colors.entries)
          PanelSegment(
            label: _confidenceLabel(entry.key),
            value: counts[entry.key] ?? 0,
            color: entry.value,
            selected: _selectedConfidence == entry.key,
            onTap: () => _updateFilters(
              () => _selectedConfidence = _selectedConfidence == entry.key
                  ? _all
                  : entry.key,
            ),
          ),
      ],
    );
  }

  String? _regionName(
    Map<String, dynamic> detection,
    List<ChileRegion> regions,
  ) {
    final latitude = detection['location_lat'];
    final longitude = detection['location_lng'];
    if (latitude is! num || longitude is! num) return null;
    return findChileRegionContaining(
      LatLng(latitude.toDouble(), longitude.toDouble()),
      regions,
    )?.name;
  }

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
                onRetry: () => setState(() {
                  _regionsFuture = ChileRegion.loadAll();
                }),
              );
            }

            final regions = regionSnapshot.data ?? const <ChileRegion>[];
            final filtered = _sortDetections(
              _filterDetections(allDetections, regions),
            );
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

    final wide = MediaQuery.sizeOf(context).width >= 900;
    Widget sortHeader(String label, _DetectionSort sort) => PanelSortHeader(
      label: label,
      active: _sort == sort,
      ascending: _sortAscending,
      onTap: () => _sortBy(sort),
    );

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
            _buildToolbar(allDetections, filtered, regions),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const _EmptyState(
                icon: Icons.search_off_outlined,
                message: 'No hay avistamientos que coincidan con los filtros.',
              )
            else
              Container(
                decoration: AppTheme.cardDecoration(),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (wide)
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        color: AppColors.surfaceElevated,
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 64,
                              child: _TableHeaderLabel('Foto'),
                            ),
                            Expanded(
                              flex: 3,
                              child: sortHeader(
                                'Especie',
                                _DetectionSort.species,
                              ),
                            ),
                            const Expanded(
                              flex: 3,
                              child: _TableHeaderLabel('Hábitat'),
                            ),
                            Expanded(
                              flex: 2,
                              child: sortHeader(
                                'Explorador',
                                _DetectionSort.explorer,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: sortHeader(
                                'Confianza',
                                _DetectionSort.confidence,
                              ),
                            ),
                            const Expanded(
                              flex: 3,
                              child: _TableHeaderLabel('Ubicación'),
                            ),
                            Expanded(
                              flex: 2,
                              child: sortHeader('Fecha', _DetectionSort.date),
                            ),
                            const SizedBox(
                              width: 76,
                              child: _TableHeaderLabel('Acciones'),
                            ),
                          ],
                        ),
                      ),
                    for (final (index, detection) in pageDetections.indexed)
                      Container(
                        decoration: BoxDecoration(
                          border: index == 0
                              ? null
                              : Border(
                                  top: BorderSide(color: AppColors.divider),
                                ),
                        ),
                        child: _ModernDetectionRow(
                          key: ValueKey(detection['id']),
                          detection: detection,
                          regionName: _regionName(detection, regions),
                          onViewDetail: () => widget.onViewDetail(detection),
                          onDelete: () {
                            final id = (detection['id'] as num?)?.toInt();
                            if (id != null) widget.onDelete(id);
                          },
                        ),
                      ),
                    _LocalPagination(
                      count: filtered.length,
                      pageSize: _pageSize,
                      page: _page,
                      onPageChanged: (page) {
                        setState(() => _page = page);
                        _scrollController.jumpTo(0);
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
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
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ModernDetectionRow extends StatefulWidget {
  final Map<String, dynamic> detection;
  final String? regionName;
  final VoidCallback onViewDetail;
  final VoidCallback onDelete;

  const _ModernDetectionRow({
    super.key,
    required this.detection,
    required this.regionName,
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
        : 'Sin GPS';
    final place = !hasGps
        ? 'Sin GPS'
        : widget.regionName ?? 'Fuera de zonas cartografiadas';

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
                      '$createdAt · $place',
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Text(
                    species?['habitat']?.toString() ?? 'No especificado',
                    style: AppTheme.bodyStyle(),
                    maxLines: 2,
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
                        maxLines: 1,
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

              // 6. Región y coordenadas
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Row(
                    children: [
                      Icon(
                        hasGps
                            ? Icons.location_on_outlined
                            : Icons.location_off_outlined,
                        size: 16,
                        color: hasGps
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: hasGps
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            if (hasGps)
                              Text(
                                coords,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 7. Fecha y hora
              Expanded(
                flex: 2,
                child: Text(
                  createdAt,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // 8. Botones de Acción estilizados
              SizedBox(
                width: 76,
                child: Row(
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
