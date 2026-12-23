import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/colors.dart';

/// Tarjeta base de las secciones del panel.
class PanelCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  /// Con altura fija, el contenido ocupa el espacio disponible.
  final double? height;

  const PanelCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 16),
          if (height == null) child else Expanded(child: child),
        ],
      ),
    );
  }
}

/// Indicador con ícono, valor y detalle. Puede actuar como filtro.
class PanelStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  const PanelStat({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.cardRadius);
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: Container(
        decoration: AppTheme.cardDecoration().copyWith(
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            hoverColor: AppColors.primary.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 21, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          maxLines: 1,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 24,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (detail != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            detail!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reparte elementos en columnas iguales según el ancho disponible.
class PanelGrid extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;
  final double spacing;

  const PanelGrid({
    super.key,
    required this.children,
    this.minItemWidth = 230,
    this.maxColumns = 4,
    this.spacing = 14,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        var columns =
            ((constraints.maxWidth + spacing) / (minItemWidth + spacing))
                .floor()
                .clamp(1, maxColumns);
        // Evita dejar una tarjeta sola en la última fila.
        if (children.length == 4 && columns == 3) columns = 2;
        final width =
            ((constraints.maxWidth - spacing * (columns - 1)) / columns)
                .floorToDouble();
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class PanelBarEntry {
  final String label;
  final int value;
  final VoidCallback? onTap;

  const PanelBarEntry(this.label, this.value, {this.onTap});
}

/// Barras horizontales de una sola serie, con el valor al final.
class PanelBarList extends StatelessWidget {
  final List<PanelBarEntry> entries;
  final String unit;
  final String emptyMessage;

  const PanelBarList({
    super.key,
    required this.entries,
    required this.unit,
    this.emptyMessage = 'Sin datos todavía.',
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return _PanelEmpty(emptyMessage);
    final maximum = entries.fold<int>(
      0,
      (current, entry) => entry.value > current ? entry.value : current,
    );
    // Si la letra es más grande y no caben todas, se desplazan.
    return SingleChildScrollView(
      primary: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in entries)
            _PanelMeter(
              label: entry.label,
              figure: '${entry.value}',
              ratio: maximum == 0 ? 0 : entry.value / maximum,
              tooltip: '${entry.label}: ${entry.value} $unit',
              showTrack: false,
              onTap: entry.onTap,
            ),
        ],
      ),
    );
  }
}

/// Avance de varias proporciones, cada una contra su propio total.
class PanelMeterList extends StatelessWidget {
  final List<({String label, int value, int total})> entries;

  const PanelMeterList({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    // Si la letra es más grande y no caben todas, se desplazan.
    return SingleChildScrollView(
      primary: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in entries)
            _PanelMeter(
              label: entry.label,
              figure: '${entry.value} de ${entry.total}',
              ratio: entry.total == 0 ? 0 : entry.value / entry.total,
              tooltip: entry.total == 0
                  ? entry.label
                  : '${entry.label}: '
                        '${(entry.value * 100 / entry.total).toStringAsFixed(0)}%',
              showTrack: true,
            ),
        ],
      ),
    );
  }
}

class _PanelMeter extends StatelessWidget {
  final String label;
  final String figure;
  final double ratio;
  final String tooltip;
  final bool showTrack;
  final VoidCallback? onTap;

  const _PanelMeter({
    required this.label,
    required this.figure,
    required this.ratio,
    required this.tooltip,
    required this.showTrack,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    figure,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                height: 8,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: showTrack ? AppColors.primaryLight : null,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: FractionallySizedBox(
                  widthFactor: ratio.clamp(0.0, 1.0).toDouble(),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PanelSegment {
  final String label;
  final int value;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  const PanelSegment({
    required this.label,
    required this.value,
    required this.color,
    this.selected = false,
    this.onTap,
  });
}

/// Un total dividido en partes, con su detalle debajo.
class PanelSegmentedBar extends StatelessWidget {
  final List<PanelSegment> segments;

  /// Muestra el detalle en una fila en vez de una lista.
  final bool inline;

  const PanelSegmentedBar({
    super.key,
    required this.segments,
    this.inline = false,
  });

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (sum, item) => sum + item.value);
    if (total == 0) return const _PanelEmpty('Sin datos todavía.');
    final visible = segments.where((item) => item.value > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                for (final (index, item) in visible.indexed) ...[
                  if (index > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: item.value,
                    child: Tooltip(
                      message: _describe(item, total),
                      child: ColoredBox(
                        color: item.color,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (inline)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final item in segments) _legend(item, total)],
          )
        else
          for (final item in segments) _legend(item, total),
      ],
    );
  }

  String _describe(PanelSegment item, int total) =>
      '${item.label}: ${item.value} de $total '
      '(${(item.value * 100 / total).toStringAsFixed(0)}%)';

  Widget _legend(PanelSegment item, int total) {
    final name = Text(
      item.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: item.selected ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(8),
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: item.onTap == null ? 0 : 8,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: item.selected ? AppColors.primaryLight : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: item.color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 8),
            if (inline) name else Expanded(child: name),
            const SizedBox(width: 8),
            Text(
              '${item.value}',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Columnas verticales para pocas categorías ordenadas, como horas o meses.
class PanelColumnChart extends StatelessWidget {
  final List<({String label, String detail, int value})> entries;
  final String unit;

  const PanelColumnChart({
    super.key,
    required this.entries,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final maximum = entries.fold<int>(
      0,
      (current, entry) => entry.value > current ? entry.value : current,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in entries)
          Expanded(
            child: Tooltip(
              message: '${entry.detail}: ${entry.value} $unit',
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.divider),
                        ),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          const labelHeight = 20.0;
                          final available =
                              (constraints.maxHeight - labelHeight).clamp(
                                0.0,
                                double.infinity,
                              );
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: labelHeight,
                                child: Text(
                                  '${entry.value}',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: maximum == 0
                                    ? 0
                                    : available * entry.value / maximum,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.label,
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
          ),
      ],
    );
  }
}

class _PanelEmpty extends StatelessWidget {
  final String message;

  const _PanelEmpty(this.message);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(message, style: AppTheme.bodyStyle()),
  );
}

/// Buscador de las barras de herramientas.
class PanelSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const PanelSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.textSecondary,
        ),
        isDense: true,
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        enabledBorder: border(AppColors.divider),
        focusedBorder: border(AppColors.primary),
      ),
    );
  }
}

/// Filtro compacto: muestra su nombre y, al usarse, el valor elegido.
class PanelFilter<T> extends StatelessWidget {
  final String label;
  final IconData? icon;
  final T value;

  /// Valor sin filtrar. Con `null`, el valor elegido se muestra siempre.
  final T? defaultValue;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const PanelFilter({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.defaultValue,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final active = defaultValue != null && value != defaultValue;
    final showValue = defaultValue == null || active;
    final foreground = active ? AppColors.primary : AppColors.textPrimary;

    return PopupMenuButton<T>(
      tooltip: label,
      onSelected: onChanged,
      color: AppColors.surface,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(
        minWidth: 200,
        maxWidth: 340,
        maxHeight: 380,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.divider),
      ),
      itemBuilder: (context) => [
        for (final option in options.entries)
          PopupMenuItem<T>(
            value: option.key,
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option.value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: option.key == value
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (option.key == value)
                  Icon(Icons.check_rounded, size: 18, color: AppColors.primary),
              ],
            ),
          ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryLight : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.divider,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 210),
              child: Text(
                showValue ? '$label: ${options[value] ?? value}' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 18, color: foreground),
          ],
        ),
      ),
    );
  }
}

/// Barra única con búsqueda, filtros, filtros activos y resultados.
class PanelToolbar extends StatelessWidget {
  final Widget search;
  final List<Widget> filters;
  final List<Widget> trailing;
  final String resultLabel;
  final List<({String label, VoidCallback onRemove})> activeFilters;
  final VoidCallback onClear;

  /// Contenido opcional al pie, como un resumen de los resultados.
  final Widget? footer;

  const PanelToolbar({
    super.key,
    required this.search,
    this.filters = const [],
    required this.resultLabel,
    required this.activeFilters,
    required this.onClear,
    this.trailing = const [],
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final options = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: trailing,
              );
              if (trailing.isEmpty) return search;
              if (constraints.maxWidth < 720) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [search, const SizedBox(height: 10), options],
                );
              }
              return Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  options,
                ],
              );
            },
          ),
          if (filters.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: filters),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                resultLabel,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final filter in activeFilters)
                InputChip(
                  label: Text(filter.label),
                  labelStyle: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                  ),
                  backgroundColor: AppColors.primaryLight,
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                  deleteButtonTooltipMessage: 'Quitar filtro',
                  onDeleted: filter.onRemove,
                ),
              if (activeFilters.isNotEmpty)
                TextButton(
                  onPressed: onClear,
                  child: const Text('Limpiar todo'),
                ),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}

/// Encabezado de columna que ordena la tabla al presionarlo.
class PanelSortHeader extends StatelessWidget {
  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;

  const PanelSortHeader({
    super.key,
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.textSecondary;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Tooltip(
          message: 'Ordenar por ${label.toLowerCase()}',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                !active
                    ? Icons.unfold_more_rounded
                    : ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 14,
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Título de pestaña con sus acciones.
class PanelHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;

  const PanelHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 16,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTheme.bodyStyle()),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ],
      ),
    );
  }
}

/// Muestra u oculta los gráficos para dejar la lista más arriba.
class PanelChartsToggle extends StatelessWidget {
  final bool visible;
  final VoidCallback onPressed;

  const PanelChartsToggle({
    super.key,
    required this.visible,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.bar_chart_rounded, size: 18),
      label: Text(visible ? 'Ocultar gráficos' : 'Mostrar gráficos'),
    );
  }
}
