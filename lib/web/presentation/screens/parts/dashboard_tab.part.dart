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
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Resumen operativo',
                    style: AppTheme.headingStyle(),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar resumen',
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 20),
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
                  onViewAllTap: widget.onViewAllTap,
                );
              },
            ),
            const SizedBox(height: 20),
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
                return Column(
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1100
            ? 4
            : constraints.maxWidth > 620
            ? 2
            : 1;
        final cards = [
          _KpiCard(
            icon: Icons.travel_explore_outlined,
            label: 'Registros totales',
            value: stats.totalDetections.toString(),
            color: AppColors.primary,
            onTap: () => onSelectTab(AdminTab.detections),
          ),
          _KpiCard(
            icon: Icons.pets_outlined,
            label: 'Especies registradas',
            value: stats.totalSpecies.toString(),
            color: AppColors.confidenceHigh,
            onTap: () => onSelectTab(AdminTab.species),
          ),
          _KpiCard(
            icon: Icons.people_alt_outlined,
            label: 'Cuentas totales',
            value: stats.totalUsers.toString(),
            color: AppColors.warning,
            onTap: () => onSelectTab(AdminTab.users),
          ),
          _KpiCard(
            icon: Icons.auto_awesome_outlined,
            label: 'Confianza media IA',
            value: '${confidencePercent.toStringAsFixed(1)}%',
            color: AppColors.confidenceMedium,
            onTap: () => onSelectTab(AdminTab.detections),
          ),
        ];

        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: constraints.maxWidth > 620 ? 3.2 : 5.0,
          children: cards,
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(width: 3, height: 42, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        style: AppTheme.bodyStyle(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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

class _SummaryAnalyticsGrid extends StatelessWidget {
  final List<Map<String, dynamic>> detections;
  final DetectionActivityLoader loadActivityDetections;
  final VoidCallback onViewAllTap;

  const _SummaryAnalyticsGrid({
    required this.detections,
    required this.loadActivityDetections,
    required this.onViewAllTap,
  });

  @override
  Widget build(BuildContext context) {
    final withGps = detections.where((d) {
      return d['location_lat'] != null && d['location_lng'] != null;
    }).length;
    final lowConfidence = detections.where((d) {
      final confidence = _normalizeConfidence(d['confidence']);
      return confidence > 0 && confidence < 60;
    }).length;

    final speciesCounts = <String, int>{};
    for (final detection in detections) {
      final species = detection['species'] as Map<String, dynamic>?;
      final name = species?['name_common']?.toString().trim();
      if (name == null || name.isEmpty) continue;
      speciesCounts[name] = (speciesCounts[name] ?? 0) + 1;
    }
    final topSpecies = speciesCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 7));
    final last7Days = detections.where((d) {
      final raw = d['created_at']?.toString();
      if (raw == null) return false;
      try {
        return DateTime.parse(raw).toLocal().isAfter(cutoff);
      } catch (_) {
        return false;
      }
    }).length;

    final gpsCoverage = detections.isEmpty
        ? 0.0
        : withGps * 100 / detections.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useWideLayout = constraints.maxWidth >= 1200;
        final chart = AnalyticsChartsSection(
          loadDetections: loadActivityDetections,
        );
        final metricCards = <Widget>[
          _SummaryMetricCard(
            label: 'Actividad 7 días',
            value: '$last7Days',
            detail: 'registros recientes',
            icon: Icons.calendar_today_outlined,
            onTap: onViewAllTap,
          ),
          _SummaryMetricCard(
            label: 'Cobertura GPS',
            value: '${gpsCoverage.toStringAsFixed(0)}%',
            detail: '$withGps de ${detections.length} muestras',
            icon: Icons.location_on_outlined,
            onTap: onViewAllTap,
          ),
          _SummaryMetricCard(
            label: 'Revisar confianza',
            value: '$lowConfidence',
            detail: 'por debajo del 60%',
            icon: Icons.warning_amber_rounded,
            tone: AppColors.warning,
            onTap: onViewAllTap,
          ),
        ];
        final sideCards = Column(
          children: [
            metricCards[0],
            const SizedBox(height: 10),
            metricCards[1],
            const SizedBox(height: 10),
            metricCards[2],
          ],
        );

        if (!useWideLayout) {
          return Column(
            children: [
              chart,
              const SizedBox(height: 12),
              sideCards,
              const SizedBox(height: 12),
              _TopSpeciesPanel(
                entries: topSpecies.take(5).toList(),
                height: 300,
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: chart),
            const SizedBox(width: 12),
            SizedBox(
              width: 270,
              height: 440,
              child: Column(
                children: [
                  Expanded(child: metricCards[0]),
                  const SizedBox(height: 10),
                  Expanded(child: metricCards[1]),
                  const SizedBox(height: 10),
                  Expanded(child: metricCards[2]),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _TopSpeciesPanel(
                entries: topSpecies.take(5).toList(),
                height: 440,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color? tone;
  final VoidCallback onTap;

  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.onTap,
    this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final color = tone ?? AppColors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 90,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(width: 3, height: 44, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: AppTheme.bodyStyle()),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}

class _TopSpeciesPanel extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final double height;

  const _TopSpeciesPanel({required this.entries, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Especies frecuentes',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Muestra reciente',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  'Sin datos',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            Expanded(
              child: Column(
                children: entries.map((entry) {
                  final maxCount = entries.first.value;
                  final ratio = maxCount == 0 ? 0.0 : entry.value / maxCount;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${entry.value}',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              color: AppColors.primary,
                              backgroundColor: AppColors.surfaceElevated,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _KpiRowSkeleton extends StatelessWidget {
  const _KpiRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1100
            ? 4
            : constraints.maxWidth > 620
            ? 2
            : 1;
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: constraints.maxWidth > 620 ? 3.2 : 5.0,
          children: List.generate(
            4,
            (_) => Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              ),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ),
        );
      },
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

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.divider),
      ),
      child: InkWell(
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
