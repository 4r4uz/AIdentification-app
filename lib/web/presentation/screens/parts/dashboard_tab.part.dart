part of '../admin_dashboard_screen.dart';

class _DashboardTab extends StatefulWidget {
  final Future<DashboardStats> statsFuture;
  final Future<List<Map<String, dynamic>>> allDetectionsFuture;
  final Future<List<Map<String, dynamic>>> recentDetectionsFuture;
  final DetectionActivityLoader loadActivityDetections;
  final ValueChanged<Map<String, dynamic>> onViewDetail;
  final VoidCallback onViewAllTap;
  final ValueChanged<AdminTab> onSelectTab;
  final VoidCallback onRetry;

  const _DashboardTab({
    required this.statsFuture,
    required this.allDetectionsFuture,
    required this.recentDetectionsFuture,
    required this.loadActivityDetections,
    required this.onViewDetail,
    required this.onViewAllTap,
    required this.onSelectTab,
    required this.onRetry,
  });

  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
            PanelHeader(
              title: 'Resumen operativo',
              subtitle: 'Actividad y calidad de los avistamientos',
              actions: [
                IconButton(
                  tooltip: 'Actualizar resumen',
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<DashboardStats>(
              future: widget.statsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const _KpiRowSkeleton();
                }
                if (snapshot.hasError) {
                  return _ErrorState(
                    message: 'No se pudieron cargar las estadísticas.',
                    onRetry: widget.onRetry,
                  );
                }
                final stats = snapshot.data ?? DashboardStats.empty();
                return _KpiRow(stats: stats, onSelectTab: widget.onSelectTab);
              },
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: widget.allDetectionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return SizedBox(
                    height: 300,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }
                final detections =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                return _SummaryAnalyticsGrid(
                  detections: detections,
                  loadActivityDetections: widget.loadActivityDetections,
                );
              },
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Últimos registros', style: AppTheme.headingStyle()),
                TextButton.icon(
                  onPressed: widget.onViewAllTap,
                  icon: Icon(
                    Icons.arrow_forward,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  label: Text(
                    'Ver todos',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: widget.recentDetectionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return _ErrorState(
                    message:
                        'No se pudieron cargar los avistamientos recientes.',
                    onRetry: widget.onRetry,
                  );
                }
                final detections = snapshot.data ?? [];
                if (detections.isEmpty) {
                  return const _EmptyState(
                    icon: Icons.travel_explore_outlined,
                    message: 'Aún no hay avistamientos registrados en la plataforma.',
                  );
                }
                return PanelGrid(
                  minItemWidth: 440,
                  maxColumns: 2,
                  spacing: 10,
                  children: detections
                      .map(
                        (d) => _RecentDetectionTile(
                          detection: d,
                          onTap: () => widget.onViewDetail(d),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiRow extends StatelessWidget {
  final DashboardStats stats;
  final ValueChanged<AdminTab> onSelectTab;

  const _KpiRow({required this.stats, required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final confidencePercent = stats.averageConfidence <= 1.0
        ? stats.averageConfidence * 100
        : stats.averageConfidence;

    return PanelGrid(
      children: [
        PanelStat(
          icon: Icons.travel_explore_outlined,
          label: 'Registros totales',
          value: '${stats.totalDetections}',
          onTap: () => onSelectTab(AdminTab.detections),
        ),
        PanelStat(
          icon: Icons.pets_outlined,
          label: 'Especies registradas',
          value: '${stats.totalSpecies}',
          onTap: () => onSelectTab(AdminTab.species),
        ),
        PanelStat(
          icon: Icons.people_alt_outlined,
          label: 'Cuentas totales',
          value: '${stats.totalUsers}',
          onTap: () => onSelectTab(AdminTab.users),
        ),
        PanelStat(
          icon: Icons.auto_awesome_outlined,
          label: 'Confianza media IA',
          value: '${confidencePercent.toStringAsFixed(1)}%',
          onTap: () => onSelectTab(AdminTab.detections),
        ),
      ],
    );
  }
}

class _KpiRowSkeleton extends StatelessWidget {
  const _KpiRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return PanelGrid(
      children: List.generate(
        4,
        (_) => Container(height: 78, decoration: AppTheme.cardDecoration()),
      ),
    );
  }
}

/// Gráficos del resumen, calculados sobre los registros más recientes.
class _SummaryAnalyticsGrid extends StatelessWidget {
  static const double _mainHeight = 390;
  static const double _detailHeight = 296;

  /// Límite de la consulta que alimenta el resumen.
  static const int _sampleLimit = 100;

  final List<Map<String, dynamic>> detections;
  final DetectionActivityLoader loadActivityDetections;

  const _SummaryAnalyticsGrid({
    required this.detections,
    required this.loadActivityDetections,
  });

  static List<PanelBarEntry> _ranking(Iterable<String?> names, int limit) {
    final counts = <String, int>{};
    for (final raw in names) {
      final name = raw?.trim() ?? '';
      if (name.isEmpty) continue;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return [
      for (final entry in sorted.take(limit))
        PanelBarEntry(entry.key, entry.value),
    ];
  }

  @override
  Widget build(BuildContext context) {
    var high = 0, medium = 0, low = 0, unknown = 0;
    var withGps = 0, withPhoto = 0, classified = 0;
    final byPeriod = [0, 0, 0, 0];

    for (final detection in detections) {
      final confidence = _normalizeConfidence(detection['confidence']);
      if (detection['confidence'] == null) {
        unknown++;
      } else if (confidence >= 80) {
        high++;
      } else if (confidence >= 60) {
        medium++;
      } else {
        low++;
      }

      if (detection['location_lat'] != null &&
          detection['location_lng'] != null) {
        withGps++;
      }
      if ((detection['image_path']?.toString().trim() ?? '').isNotEmpty) {
        withPhoto++;
      }
      if (detection['species_id'] != null) classified++;

      final date = DateTime.tryParse(detection['created_at']?.toString() ?? '')
          ?.toLocal();
      if (date != null) byPeriod[date.hour ~/ 6]++;
    }

    final total = detections.length;
    final sample = total >= _sampleLimit
        ? 'Últimos $total registros'
        : 'Todos los registros';

    final chart = AnalyticsChartsSection(
      loadDetections: loadActivityDetections,
      height: _mainHeight,
    );
    final topSpecies = PanelCard(
      title: 'Especies más avistadas',
      subtitle: sample,
      height: _mainHeight,
      child: PanelBarList(
        unit: 'avistamientos',
        entries: _ranking(
          detections.map(
            (item) => (item['species'] as Map<String, dynamic>?)?['name_common']
                ?.toString(),
          ),
          6,
        ),
      ),
    );

    final details = [
      PanelCard(
        title: 'Confianza de la IA',
        subtitle: sample,
        height: _detailHeight,
        child: PanelSegmentedBar(
          segments: [
            PanelSegment(
              label: 'Alta, 80% o más',
              value: high,
              color: AppColors.confidenceHigh,
            ),
            PanelSegment(
              label: 'Media, 60 a 79%',
              value: medium,
              color: AppColors.confidenceMedium,
            ),
            PanelSegment(
              label: 'Baja, por revisar',
              value: low,
              color: AppColors.confidenceLow,
            ),
            if (unknown > 0)
              PanelSegment(
                label: 'Sin dato',
                value: unknown,
                color: AppColors.textMuted,
              ),
          ],
        ),
      ),
      PanelCard(
        title: 'Calidad de los datos',
        subtitle: sample,
        height: _detailHeight,
        child: PanelMeterList(
          entries: [
            (label: 'Con ubicación GPS', value: withGps, total: total),
            (label: 'Con foto', value: withPhoto, total: total),
            (label: 'Con especie asignada', value: classified, total: total),
          ],
        ),
      ),
      PanelCard(
        title: 'Exploradores más activos',
        subtitle: sample,
        height: _detailHeight,
        child: PanelBarList(
          unit: 'avistamientos',
          entries: _ranking(
            detections.map(
              (item) => (item['profiles'] as Map<String, dynamic>?)?['username']
                  ?.toString(),
            ),
            4,
          ),
        ),
      ),
      PanelCard(
        title: 'Horario de los avistamientos',
        subtitle: sample,
        height: _detailHeight,
        child: PanelColumnChart(
          unit: 'avistamientos',
          entries: [
            (label: 'Madrugada', detail: '00:00 a 05:59', value: byPeriod[0]),
            (label: 'Mañana', detail: '06:00 a 11:59', value: byPeriod[1]),
            (label: 'Tarde', detail: '12:00 a 17:59', value: byPeriod[2]),
            (label: 'Noche', detail: '18:00 a 23:59', value: byPeriod[3]),
          ],
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (constraints.maxWidth >= 1000)
            Row(
              children: [
                Expanded(flex: 2, child: chart),
                const SizedBox(width: 14),
                Expanded(child: topSpecies),
              ],
            )
          else ...[
            chart,
            const SizedBox(height: 14),
            topSpecies,
          ],
          const SizedBox(height: 14),
          PanelGrid(minItemWidth: 270, children: details),
        ],
      ),
    );
  }
}

class _RecentDetectionTile extends StatelessWidget {
  final Map<String, dynamic> detection;
  final VoidCallback onTap;

  const _RecentDetectionTile({required this.detection, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final species = detection['species'] as Map<String, dynamic>?;
    final profile = detection['profiles'] as Map<String, dynamic>?;
    final commonName =
        species?['name_common']?.toString() ?? 'Especie desconocida';
    final username = profile?['username']?.toString() ?? 'Usuario anónimo';
    final confidence = _normalizeConfidence(detection['confidence']);
    final createdAt = _formatDate(detection['created_at']?.toString());

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: AppColors.divider),
      ),
      child: InkWell(
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              DetectionThumbnail(
                imagePath: detection['image_path']?.toString(),
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            commonName,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reportado por $username · $createdAt',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyStyle(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ConfidenceChip(percent: confidence),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                color: AppColors.textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
