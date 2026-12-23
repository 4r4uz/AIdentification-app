part of '../admin_dashboard_screen.dart';

enum _BillingSection { subscriptions, payments, events }

class _BillingTab extends StatefulWidget {
  final AdminService adminService;

  const _BillingTab({required this.adminService});

  @override
  State<_BillingTab> createState() => _BillingTabState();
}

class _BillingTabState extends State<_BillingTab> {
  /// Igual al tamaño que pide `AdminService.getBillingAdminPage`.
  static const int _pageSize = 25;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  late Future<BillingAdminPage> _pageFuture;
  _BillingSection _section = _BillingSection.subscriptions;
  String _status = 'all';
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _pageFuture = _loadPage();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<BillingAdminPage> _loadPage() {
    return widget.adminService.getBillingAdminPage(
      section: _section.name,
      page: _page,
      status: _status,
      search: _searchController.text.trim(),
    );
  }

  void _reload({bool resetPage = false}) {
    _searchDebounce?.cancel();
    if (resetPage) _page = 0;
    // Con llaves: setState falla si la función devuelve el Future.
    setState(() {
      _pageFuture = _loadPage();
    });
  }

  void _show(_BillingSection section, {String status = 'all'}) {
    _searchDebounce?.cancel();
    setState(() {
      if (_section != section) _searchController.clear();
      _section = section;
      _status = status;
      _page = 0;
      _pageFuture = _loadPage();
    });
  }

  void _filterByStatus(String status) {
    _status = status;
    _reload(resetPage: true);
  }

  List<String> get _statuses {
    switch (_section) {
      case _BillingSection.subscriptions:
        return const [
          'all',
          'active',
          'trialing',
          'past_due',
          'canceled',
          'unpaid',
          'expired',
          'incomplete',
        ];
      case _BillingSection.payments:
        return const [
          'all',
          'paid',
          'pending',
          'failed',
          'refunded',
          'partially_refunded',
          'disputed',
        ];
      case _BillingSection.events:
        return const ['all', 'pending', 'processed', 'failed'];
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'all':
        return 'Todos';
      case 'active':
        return 'Activa';
      case 'trialing':
        return 'En prueba';
      case 'past_due':
        return 'Pago pendiente';
      case 'canceled':
        return 'Cancelada';
      case 'unpaid':
        return 'Impaga';
      case 'expired':
        return 'Vencida';
      case 'incomplete':
        return 'Incompleta';
      case 'paid':
        return 'Pagado';
      case 'pending':
        return 'Pendiente';
      case 'failed':
        return 'Fallido';
      case 'refunded':
        return 'Reembolsado';
      case 'partially_refunded':
        return 'Reembolso parcial';
      case 'disputed':
        return 'En disputa';
      case 'processed':
        return 'Procesado';
      default:
        return status;
    }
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(
              title: 'Suscripciones',
              subtitle: 'Planes, pagos y avisos del proveedor de pagos',
              actions: [
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<BillingAdminPage>(
              future: _pageFuture,
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                if (snapshot.hasError && !waiting) {
                  return _buildError(snapshot.error);
                }
                final page = snapshot.data;
                if (page == null) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 80),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildMetrics(page.metrics),
                    const SizedBox(height: 18),
                    _buildSections(),
                    const SizedBox(height: 14),
                    _buildToolbar(waiting ? null : page.totalCount),
                    const SizedBox(height: 14),
                    // Los registros anteriores no calzan con otra sección.
                    if (waiting)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    else if (page.items.isEmpty)
                      _EmptyState(
                        icon: Icons.receipt_long_outlined,
                        message:
                            _status == 'all' && _searchController.text.isEmpty
                            ? 'Todavía no hay registros en esta sección.'
                            : 'No hay registros que coincidan con los filtros.',
                      )
                    else
                      _buildRecordsTable(page.items, page.totalCount),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetrics(BillingAdminMetrics metrics) {
    bool isShowing(_BillingSection section, String status) =>
        _section == section && _status == status;
    // Presionar el filtro activo lo quita.
    void toggle(_BillingSection section, String status) =>
        _show(section, status: isShowing(section, status) ? 'all' : status);

    final hasSubscriptions =
        metrics.activeSubscriptions + metrics.pastDueSubscriptions > 0;
    final hasPayments = metrics.paidPayments + metrics.failedPayments > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelGrid(
          minItemWidth: 215,
          maxColumns: 5,
          children: [
            PanelStat(
              icon: Icons.autorenew_rounded,
              label: 'Suscripciones con acceso',
              value: '${metrics.activeSubscriptions}',
              detail: 'Activas o en prueba',
              onTap: () => _show(_BillingSection.subscriptions),
            ),
            PanelStat(
              icon: Icons.schedule_rounded,
              label: 'Con pago pendiente',
              value: '${metrics.pastDueSubscriptions}',
              detail: 'Suscripciones',
              selected: isShowing(_BillingSection.subscriptions, 'past_due'),
              onTap: () => toggle(_BillingSection.subscriptions, 'past_due'),
            ),
            PanelStat(
              icon: Icons.check_circle_outline_rounded,
              label: 'Pagos aprobados',
              value: '${metrics.paidPayments}',
              detail: 'En total',
              selected: isShowing(_BillingSection.payments, 'paid'),
              onTap: () => toggle(_BillingSection.payments, 'paid'),
            ),
            PanelStat(
              icon: Icons.error_outline_rounded,
              label: 'Pagos fallidos',
              value: '${metrics.failedPayments}',
              detail: 'En total',
              selected: isShowing(_BillingSection.payments, 'failed'),
              onTap: () => toggle(_BillingSection.payments, 'failed'),
            ),
            PanelStat(
              icon: Icons.pending_actions_outlined,
              label: 'Eventos sin procesar',
              value: '${metrics.pendingEvents}',
              detail: 'Avisos del proveedor',
              onTap: () => _show(_BillingSection.events),
            ),
          ],
        ),
        if (hasSubscriptions || hasPayments) ...[
          const SizedBox(height: 14),
          PanelGrid(
            minItemWidth: 420,
            maxColumns: 2,
            children: [
              PanelCard(
                title: 'Estado de las suscripciones',
                height: 170,
                child: PanelSegmentedBar(
                  segments: [
                    PanelSegment(
                      label: 'Con acceso',
                      value: metrics.activeSubscriptions,
                      color: AppColors.success,
                    ),
                    PanelSegment(
                      label: 'Con pago pendiente',
                      value: metrics.pastDueSubscriptions,
                      color: AppColors.warning,
                    ),
                  ],
                ),
              ),
              PanelCard(
                title: 'Resultado de los pagos',
                height: 170,
                child: PanelSegmentedBar(
                  segments: [
                    PanelSegment(
                      label: 'Aprobados',
                      value: metrics.paidPayments,
                      color: AppColors.success,
                    ),
                    PanelSegment(
                      label: 'Fallidos',
                      value: metrics.failedPayments,
                      color: AppColors.error,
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

  Widget _buildSections() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SegmentedButton<_BillingSection>(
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
            value: _BillingSection.subscriptions,
            icon: Icon(Icons.autorenew_rounded, size: 18),
            label: Text('Suscripciones'),
          ),
          ButtonSegment(
            value: _BillingSection.payments,
            icon: Icon(Icons.payments_outlined, size: 18),
            label: Text('Pagos'),
          ),
          ButtonSegment(
            value: _BillingSection.events,
            icon: Icon(Icons.notifications_active_outlined, size: 18),
            label: Text('Eventos'),
          ),
        ],
        selected: {_section},
        onSelectionChanged: (selection) => _show(selection.first),
      ),
    );
  }

  Widget _buildToolbar(int? resultCount) {
    final query = _searchController.text.trim();
    return PanelToolbar(
      search: PanelSearchField(
        controller: _searchController,
        hint: switch (_section) {
          _BillingSection.subscriptions => 'Buscar usuario, plan o ID',
          _BillingSection.payments => 'Buscar usuario, proveedor o ID de pago',
          _BillingSection.events => 'Buscar tipo de evento, proveedor o ID',
        },
        onChanged: (_) {
          _searchDebounce?.cancel();
          _searchDebounce = Timer(
            const Duration(milliseconds: 400),
            () => _reload(resetPage: true),
          );
        },
      ),
      trailing: [
        PanelFilter<String>(
          label: 'Estado',
          icon: Icons.tune_rounded,
          value: _status,
          defaultValue: 'all',
          options: {
            for (final status in _statuses) status: _statusLabel(status),
          },
          onChanged: _filterByStatus,
        ),
      ],
      resultLabel: switch (resultCount) {
        null => 'Cargando registros',
        1 => '1 registro',
        _ => '$resultCount registros',
      },
      activeFilters: [
        if (query.isNotEmpty)
          (
            label: 'Búsqueda: $query',
            onRemove: () {
              _searchController.clear();
              _reload(resetPage: true);
            },
          ),
        if (_status != 'all')
          (
            label: _statusLabel(_status),
            onRemove: () => _filterByStatus('all'),
          ),
      ],
      onClear: () {
        _searchController.clear();
        _filterByStatus('all');
      },
    );
  }

  /// Columnas de la sección, con su ancho relativo.
  List<(String, int)> get _columns => switch (_section) {
    _BillingSection.subscriptions => const [
      ('Usuario', 3),
      ('Plan', 2),
      ('Proveedor', 2),
      ('Estado', 2),
      ('Vigencia', 2),
      ('Cancelación', 2),
    ],
    _BillingSection.payments => const [
      ('Usuario', 3),
      ('Proveedor', 2),
      ('ID de pago', 3),
      ('Importe', 2),
      ('Estado', 2),
      ('Fecha', 2),
    ],
    _BillingSection.events => const [
      ('Tipo', 3),
      ('Proveedor', 2),
      ('ID de evento', 3),
      ('Procesamiento', 2),
      ('Recibido', 2),
    ],
  };

  Widget _buildRecordsTable(List<Map<String, dynamic>> items, int totalCount) {
    final columns = _columns;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        return Container(
          decoration: AppTheme.cardDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (isWide)
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: AppColors.surfaceElevated,
                  child: Row(
                    children: [
                      for (final (label, flex) in columns)
                        Expanded(flex: flex, child: _TableHeaderLabel(label)),
                    ],
                  ),
                ),
              for (final (index, item) in items.indexed) ...[
                if (index > 0) Divider(height: 1, color: AppColors.divider),
                InkWell(
                  onTap: () => _showRecordDetails(item),
                  hoverColor: AppColors.primary.withValues(alpha: 0.05),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    child: isWide
                        ? _buildWideRow(_cellsFor(item))
                        : _buildCompactRow(_cellsFor(item)),
                  ),
                ),
              ],
              _LocalPagination(
                count: totalCount,
                pageSize: _pageSize,
                page: _page,
                onPageChanged: (page) {
                  _page = page;
                  _reload();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWideRow(List<Widget> cells) {
    return Row(
      children: [
        for (final (index, (_, flex)) in _columns.indexed)
          Expanded(
            flex: flex,
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: cells[index],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompactRow(List<Widget> cells) {
    return Column(
      children: [
        for (final (index, (label, _)) in _columns.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(label, style: AppTheme.bodyStyle()),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: cells[index],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _cellsFor(Map<String, dynamic> item) {
    switch (_section) {
      case _BillingSection.subscriptions:
        return [
          _userCell(item),
          _textCell(item['plan_code']),
          _textCell(item['provider']),
          _statusChip(_text(item['status'])),
          _textCell(_formatDate(item['current_period_end'])),
          _textCell(
            item['cancel_at_period_end'] == true ? 'Al finalizar' : 'No',
          ),
        ];
      case _BillingSection.payments:
        return [
          _userCell(item),
          _textCell(item['provider']),
          _textCell(item['provider_payment_id']),
          _textCell(_formatAmount(item)),
          _statusChip(_text(item['status'])),
          _textCell(_formatDate(item['paid_at'] ?? item['created_at'])),
        ];
      case _BillingSection.events:
        final processingStatus = _text(item['processing_error']) != '—'
            ? 'failed'
            : item['processed_at'] == null
            ? 'pending'
            : 'processed';
        return [
          _textCell(item['event_type']),
          _textCell(item['provider']),
          _textCell(item['provider_event_id']),
          _statusChip(processingStatus),
          _textCell(_formatDate(item['received_at'])),
        ];
    }
  }

  Widget _userCell(Map<String, dynamic> item) {
    final username = _text(item['username']);
    return Text(
      username == '—' ? 'Sin nombre' : username,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _textCell(Object? value) {
    final text = _text(value);
    return Tooltip(
      message: text,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.bodyStyle(),
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'active' || 'paid' || 'processed' => AppColors.success,
      'past_due' || 'pending' || 'trialing' => AppColors.warning,
      'failed' || 'unpaid' || 'disputed' => AppColors.error,
      _ => AppColors.textSecondary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(color: color, fontSize: 12),
      ),
    );
  }

  Widget _buildError(Object? error) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No se pudo cargar la información de facturación.',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            error?.toString() ?? 'Error desconocido.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showRecordDetails(Map<String, dynamic> item) async {
    final dialogWidth = (MediaQuery.sizeOf(context).width - 48)
        .clamp(0.0, 560.0)
        .toDouble();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        ),
        title: Text('Detalle del registro', style: AppTheme.headingStyle()),
        content: SizedBox(
          width: dialogWidth,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: item.entries
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 160,
                            child: Text(
                              _fieldLabels[entry.key] ?? entry.key,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: SelectableText(
                              _text(entry.value),
                              style: TextStyle(color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  /// Nombres de los campos en el detalle. Los demás se muestran tal cual.
  static const Map<String, String> _fieldLabels = {
    'id': 'ID',
    'user_id': 'ID de usuario',
    'username': 'Usuario',
    'plan_code': 'Plan',
    'provider': 'Proveedor',
    'status': 'Estado',
    'current_period_end': 'Vigencia',
    'cancel_at_period_end': 'Cancela al finalizar',
    'provider_subscription_id': 'ID de suscripción',
    'provider_payment_id': 'ID de pago',
    'amount_minor': 'Importe en unidad mínima',
    'currency': 'Moneda',
    'paid_at': 'Pagado',
    'created_at': 'Creado',
    'provider_event_id': 'ID de evento',
    'event_type': 'Tipo de evento',
    'received_at': 'Recibido',
    'processed_at': 'Procesado',
    'processing_error': 'Error de procesamiento',
  };

  /// Monedas sin decimales: su unidad mínima ya es el importe.
  static const Set<String> _wholeCurrencies = {'CLP', 'JPY', 'KRW', 'PYG'};

  String _formatAmount(Map<String, dynamic> item) {
    final amount = num.tryParse(_text(item['amount_minor']));
    if (amount == null) return '—';
    final currency = _text(item['currency']).toUpperCase();
    final isWhole = currency == '—' || _wholeCurrencies.contains(currency);
    final parts = (isWhole ? amount : amount / 100)
        .toStringAsFixed(isWhole ? 0 : 2)
        .split('.');
    final digits = parts.first.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (match) => '${match[1]}.',
    );
    final value = parts.length == 1 ? digits : '$digits,${parts.last}';
    return currency == '—' ? value : '$value $currency';
  }

  String _formatDate(Object? value) {
    if (value == null) return '—';
    final date = DateTime.tryParse(value.toString());
    if (date == null) return value.toString();
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  String _text(Object? value) {
    if (value == null) return '—';
    final text = value.toString().trim();
    return text.isEmpty ? '—' : text;
  }
}
