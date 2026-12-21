import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/colors.dart';

typedef DetectionActivityLoader = Future<List<Map<String, dynamic>>> Function(
  DateTime start,
  DateTime end,
);

class AnalyticsChartsSection extends StatefulWidget {
  final DetectionActivityLoader loadDetections;

  const AnalyticsChartsSection({super.key, required this.loadDetections});

  @override
  State<AnalyticsChartsSection> createState() => _AnalyticsChartsSectionState();
}

class _AnalyticsChartsSectionState extends State<AnalyticsChartsSection> {
  static const _quickRanges = [7, 30, 90];
  static const _maximumDayRange = 3650;

  final _daysController = TextEditingController(text: '14');
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  late DateTime _draftStart;
  late DateTime _draftEnd;
  late Future<List<Map<String, dynamic>>> _detectionsFuture;
  int? _activePreset = 7;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _rangeEnd = _endOfDay(now);
    _rangeStart = _calendarDaysAgo(now, 6);
    _draftStart = _rangeStart;
    _draftEnd = _rangeEnd;
    _detectionsFuture = widget.loadDetections(_rangeStart, _rangeEnd);
  }

  @override
  void dispose() {
    _daysController.dispose();
    super.dispose();
  }

  void _selectDays(int days) {
    if (days < 1 || days > _maximumDayRange) {
      _showMessage('Ingresa una cantidad entre 1 y $_maximumDayRange días.');
      return;
    }

    _daysController.text = days.toString();
    final now = DateTime.now();
    final start = _calendarDaysAgo(now, days - 1);
    _loadRange(
      start,
      _endOfDay(now),
      preset: _quickRanges.contains(days) ? days : null,
    );
  }

  void _applyDayCount() {
    final days = int.tryParse(_daysController.text.trim());
    if (days == null) {
      _showMessage('Ingresa una cantidad válida de días.');
      return;
    }
    _selectDays(days);
  }

  void _loadRange(DateTime start, DateTime end, {int? preset}) {
    final rangeStart = _startOfDay(start);
    final rangeEnd = _endOfDay(end);
    setState(() {
      _rangeStart = rangeStart;
      _rangeEnd = rangeEnd;
      _draftStart = rangeStart;
      _draftEnd = rangeEnd;
      _activePreset = preset;
      _detectionsFuture = widget.loadDetections(rangeStart, rangeEnd);
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _draftStart : _draftEnd;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _startOfDay(current),
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: isStart
          ? 'Selecciona la fecha inicial'
          : 'Selecciona la fecha final',
    );
    if (!mounted || date == null) return;

    final selected = _startOfDay(date);
    setState(() {
      if (isStart) {
        _draftStart = selected;
      } else {
        _draftEnd = selected;
      }
      _activePreset = null;
    });
  }

  void _applyCustomRange() {
    if (_startOfDay(_draftStart).isAfter(_startOfDay(_draftEnd))) {
      _showMessage('La fecha inicial debe ser anterior a la fecha final.');
      return;
    }

    _loadRange(_draftStart, _draftEnd);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 440,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Avistamientos',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.insights_outlined, size: 19, color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Rango rápido',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final days in _quickRanges)
                    _RangeChip(
                      label: '$days días',
                      selected: _activePreset == days,
                      onTap: () => _selectDays(days),
                    ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Últimos', style: AppTheme.bodyStyle()),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 96,
                      height: 38,
                      child: TextField(
                        controller: _daysController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          hintText: '14',
                          suffixText: 'días',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                        ),
                        onSubmitted: (_) => _applyDayCount(),
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: _applyDayCount,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Aplicar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DateButton(
                label: 'Desde',
                value: _formatDate(_draftStart),
                onPressed: () => _pickDate(isStart: true),
              ),
              _DateButton(
                label: 'Hasta',
                value: _formatDate(_draftEnd),
                onPressed: () => _pickDate(isStart: false),
              ),
              OutlinedButton.icon(
                onPressed: _applyCustomRange,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.filter_alt_outlined, size: 16),
                label: const Text('Aplicar rango'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _detectionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'No se pudieron cargar los avistamientos.',
                          style: AppTheme.bodyStyle(),
                          textAlign: TextAlign.center,
                        ),
                        TextButton.icon(
                          onPressed: () => _loadRange(
                            _rangeStart,
                            _rangeEnd,
                            preset: _activePreset,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  );
                }

                final detections =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                return _DetectionActivityChart(
                  detections: detections,
                  start: _rangeStart,
                  end: _rangeEnd,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DetectionActivityChart extends StatelessWidget {
  final List<Map<String, dynamic>> detections;
  final DateTime start;
  final DateTime end;

  const _DetectionActivityChart({
    required this.detections,
    required this.start,
    required this.end,
  });

  @override
  Widget build(BuildContext context) {
    if (detections.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_busy_outlined,
              color: AppColors.textMuted,
              size: 24,
            ),
            const SizedBox(height: 8),
            Text(
              'Sin avistamientos en las fechas seleccionadas.',
              style: AppTheme.bodyStyle(),
              textAlign: TextAlign.center,
            ),
            Text(
              'Prueba ampliar el rango de fechas.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      );
    }

    final daySpan = DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    final monthly = daySpan > 90;
    final buckets = _buildBuckets(monthly: monthly);
    final counts = <String, int>{
      for (final bucket in buckets) _key(bucket, monthly): 0,
    };

    for (final detection in detections) {
      final rawDate = detection['created_at']?.toString();
      if (rawDate == null) continue;

      try {
        final date = DateTime.parse(rawDate).toLocal();
        if (date.isBefore(start) || date.isAfter(end)) continue;
        final bucket = monthly
            ? DateTime(date.year, date.month)
            : DateTime(date.year, date.month, date.day);
        final key = _key(bucket, monthly);
        if (counts.containsKey(key)) {
          counts[key] = (counts[key] ?? 0) + 1;
        }
      } on FormatException {
        continue;
      }
    }

    final values = buckets
        .map((bucket) => counts[_key(bucket, monthly)] ?? 0)
        .toList();
    final maxValue = values.fold<int>(
      0,
      (max, value) => value > max ? value : max,
    );
    final maxY = (maxValue < 5 ? 5 : maxValue + 2).toDouble();
    final labelInterval = (buckets.length / 8).ceil().clamp(1, buckets.length);
    final barWidth = buckets.length > 30
        ? 5.0
        : buckets.length > 12
        ? 10.0
        : 20.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${detections.length} registros · ${_formatDate(start)} – ${_formatDate(end)}',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.surfaceElevated,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final label = _bucketLabel(
                      buckets[group.x.toInt()],
                      monthly: monthly,
                    );
                    return BarTooltipItem(
                      '$label\n',
                      TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      children: [
                        TextSpan(
                          text: '${rod.toY.toInt()} avistamientos',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= buckets.length) {
                        return const SizedBox.shrink();
                      }
                      if (index % labelInterval != 0 &&
                          index != buckets.length - 1) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _bucketLabel(buckets[index], monthly: monthly),
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    interval: (maxY / 4).ceilToDouble(),
                    getTitlesWidget: (value, meta) => Text(
                      value.toInt().toString(),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: AppColors.divider.withValues(alpha: 0.4),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(buckets.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: values[index].toDouble(),
                      color: AppColors.primary,
                      width: barWidth,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.surfaceElevated.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  List<DateTime> _buildBuckets({required bool monthly}) {
    final buckets = <DateTime>[];
    if (monthly) {
      var current = DateTime(start.year, start.month);
      final last = DateTime(end.year, end.month);
      while (!current.isAfter(last)) {
        buckets.add(current);
        current = DateTime(current.year, current.month + 1);
      }
      return buckets;
    }

    var current = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!current.isAfter(last)) {
      buckets.add(current);
      current = DateTime(current.year, current.month, current.day + 1);
    }
    return buckets;
  }

  String _key(DateTime date, bool monthly) {
    final month = date.month.toString().padLeft(2, '0');
    if (monthly) return '${date.year}-$month';
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _bucketLabel(DateTime date, {required bool monthly}) {
    if (monthly) {
      return '${date.month.toString().padLeft(2, '0')}/${(date.year % 100).toString().padLeft(2, '0')}';
    }
    return '${date.day}/${date.month}';
  }
}

class _DateButton extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onPressed;

  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(148, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        alignment: Alignment.centerLeft,
      ),
      icon: const Icon(Icons.calendar_month_outlined, size: 16),
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 10)),
          Text(value, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

DateTime _startOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

DateTime _endOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day, 23, 59, 59, 999, 999);

DateTime _calendarDaysAgo(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day - days);

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
