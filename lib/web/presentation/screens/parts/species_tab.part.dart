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

  String _searchQuery = '';
  int _page = 0;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
        final allSpecies = snapshot.data ?? [];
        final filtered = allSpecies.where((s) {
          final common = (s['name_common']?.toString() ?? '').toLowerCase();
          final scientific = (s['name_scientific']?.toString() ?? '')
              .toLowerCase();
          final habitat = (s['habitat']?.toString() ?? '').toLowerCase();
          final matchesSearch =
              _searchQuery.isEmpty ||
              common.contains(_searchQuery) ||
              scientific.contains(_searchQuery) ||
              habitat.contains(_searchQuery);

          return matchesSearch;
        }).toList();

        final pageCount = (filtered.length / _pageSize).ceil();
        if (pageCount > 0 && _page >= pageCount) _page = pageCount - 1;
        if (pageCount == 0) _page = 0;
        final start = _page * _pageSize;
        final end = start + _pageSize < filtered.length
            ? start + _pageSize
            : filtered.length;
        final pageSpecies = filtered.sublist(start, end);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Especies', style: AppTheme.headingStyle()),
                      const SizedBox(height: 3),
                      Text(
                        '${allSpecies.length} registradas',
                        style: AppTheme.bodyStyle(),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar catálogo',
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                ),
                const SizedBox(width: 6),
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
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (query) => setState(() {
                      _searchQuery = query.trim().toLowerCase();
                      _page = 0;
                    }),
                    decoration: const InputDecoration(
                      hintText:
                          'Buscar por nombre, hábitat o nombre científico',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Exportar resultados filtrados',
                  child: IconButton.outlined(
                    onPressed: filtered.isEmpty
                        ? null
                        : () {
                            CsvExporter.exportSpecies(filtered);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Exportadas ${filtered.length} especies',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.download_outlined),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${filtered.length} resultados',
                  style: AppTheme.bodyStyle(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: filtered.isEmpty
                  ? _EmptyState(
                      icon: allSpecies.isEmpty
                          ? Icons.pets_outlined
                          : Icons.search_off_outlined,
                      message: allSpecies.isEmpty
                          ? 'No hay especies. Crea la primera para iniciar el catálogo.'
                          : 'No hay especies que coincidan con la búsqueda.',
                    )
                  : LayoutBuilder(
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
                            children: [
                              if (isWide) const _SpeciesTableHeader(),
                              Expanded(
                                child: Scrollbar(
                                  controller: _scrollController,
                                  thumbVisibility: true,
                                  child: ListView.separated(
                                    controller: _scrollController,
                                    itemCount: pageSpecies.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      color: AppColors.divider,
                                    ),
                                    itemBuilder: (context, index) {
                                      final item = pageSpecies[index];
                                      return _SpeciesAdminRow(
                                        species: item,
                                        isWide: isWide,
                                        onDetails: () =>
                                            _showSpeciesDetails(context, item),
                                        onEdit: () => widget.onEdit(item),
                                        onDelete: () => widget.onDelete(item),
                                      );
                                    },
                                  ),
                                ),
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
            ),
          ],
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
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SpeciesAdminRow({
    required this.species,
    required this.isWide,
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
                        '$habitat · $createdAt',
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
