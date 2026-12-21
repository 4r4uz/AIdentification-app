import 'package:material_ui/material_ui.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/widgets/common_widgets.dart';
import '/mobile/features/gallery/data/models/species_model.dart';
import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';

class GalleryScreen extends StatefulWidget {
  final bool isActive;
  final bool isAuthenticated;
  final VoidCallback? onLoginRequired;
  final VoidCallback? onRegisterRequired;

  const GalleryScreen({
    super.key,
    this.isActive = true,
    this.isAuthenticated = true,
    this.onLoginRequired,
    this.onRegisterRequired,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final _authService = ServiceLocator.auth;
  final _speciesService = ServiceLocator.species;
  final TextEditingController _searchController = TextEditingController();

  List<SpeciesModel> _species = [];
  Set<int> _discoveredSpeciesIds = <int>{};
  bool _showDiscoveredOnly = false;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isFetching = false;
  String? _loadError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _loadSpecies();
    }
  }

  @override
  void didUpdateWidget(covariant GalleryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldReload =
        widget.isActive &&
        (!oldWidget.isActive ||
            oldWidget.isAuthenticated != widget.isAuthenticated);

    if (shouldReload) {
      if (!widget.isAuthenticated && mounted) {
        setState(() {
          _discoveredSpeciesIds = <int>{};
          _showDiscoveredOnly = false;
          _loadError = null;
        });
      }
      _loadSpecies();
    }
  }

  Future<void> _loadSpecies() async {
    if (_isFetching) return;
    _isFetching = true;
    if (!_hasLoaded) setState(() => _isLoading = true);
    setState(() => _loadError = null);

    try {
      final userId = widget.isAuthenticated
          ? _authService.currentUser?.id
          : null;
      final results = await Future.wait<List<SpeciesModel>>([
        _speciesService.getAllSpecies(),
        if (userId != null) _speciesService.getDiscoveredSpecies(userId),
      ]);
      final speciesList = results.first;

      final activeUserId = widget.isAuthenticated
          ? _authService.currentUser?.id
          : null;
      if (activeUserId != userId) {
        if (mounted && widget.isActive) {
          _isFetching = false;
          await _loadSpecies();
        }
        return;
      }

      final discoveredIds = results.length > 1
          ? results[1].map((species) => species.id).toSet()
          : <int>{};

      if (!mounted) return;

      setState(() {
        _species = speciesList;
        _discoveredSpeciesIds = discoveredIds;
        _hasLoaded = true;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading species: $e');
      if (mounted) {
        setState(() {
          _loadError = e.toString();
          _hasLoaded = true;
          _isLoading = false;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  bool _isSpeciesUnlocked(SpeciesModel species) {
    return _discoveredSpeciesIds.contains(species.id);
  }

  List<SpeciesModel> get _visibleSpecies {
    final query = _searchController.text.trim().toLowerCase();
    return _species.where((species) {
      if (_showDiscoveredOnly && !_isSpeciesUnlocked(species)) return false;
      if (query.isEmpty) return true;
      return species.nameCommon.toLowerCase().contains(query) ||
          (species.nameScientific?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  Widget _buildCollectionOverview(BuildContext context) {
    final palette = context.palette;
    final discoveredCount = _discoveredSpeciesIds.length;
    final totalCount = _species.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isAuthenticated) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Especies descubiertas',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$discoveredCount / $totalCount',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: totalCount == 0
                    ? 0
                    : (discoveredCount / totalCount).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: palette.surfaceMuted,
                color: palette.primary,
              ),
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar especie',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: palette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: palette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: palette.border),
              ),
            ),
          ),
          if (widget.isAuthenticated) ...[
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Todas')),
                ButtonSegment(value: true, label: Text('Descubiertas')),
              ],
              selected: {_showDiscoveredOnly},
              onSelectionChanged: (selection) {
                setState(() => _showDiscoveredOnly = selection.first);
              },
            ),
          ],
        ],
      ),
    );
  }

  void _openSpeciesDetails(SpeciesModel species) {
    final isUnlocked = _isSpeciesUnlocked(species);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(
                    color: context.palette.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _SpeciesImage(
                    species: species,
                    width: 52,
                    height: 52,
                    borderRadius: 18,
                    silhouette: !isUnlocked,
                    padding: const EdgeInsets.all(4),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          species.nameCommon,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (species.nameScientific != null)
                          Text(
                            species.nameScientific!,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                isUnlocked ? 'Especie descubierta' : 'Especie bloqueada',
                style: TextStyle(
                  color: isUnlocked
                      ? context.palette.success
                      : context.palette.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (species.description != null &&
                  species.description!.trim().isNotEmpty)
                Text(species.description!, style: AppTheme.bodyStyle(context))
              else
                Text(
                  'Aún no hay descripción detallada disponible para esta especie.',
                  style: AppTheme.bodyStyle(context),
                ),
              const SizedBox(height: 18),
              if (species.habitat != null && species.habitat!.trim().isNotEmpty)
                _InfoChip(label: 'Hábitat', value: species.habitat!),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleSpecies = _visibleSpecies;
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('Colección'),
            backgroundColor: context.palette.background,
          ),
          body: RefreshIndicator(
            onRefresh: _loadSpecies,
            color: context.palette.primary,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    context.palette.primarySoft.withValues(alpha: 0.42),
                    context.palette.background,
                    context.palette.background,
                  ],
                  stops: const [0, 0.3, 1],
                ),
              ),
              child: SafeArea(
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _buildCollectionOverview(context),
                    ),
                    if (_isLoading)
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: 230,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 16,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => const _SpeciesCardSkeleton(),
                            childCount: 6,
                          ),
                        ),
                      )
                    else if (_loadError != null && _species.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyStateWidget(
                          icon: Icons.cloud_off_outlined,
                          title: 'No se pudo cargar la galería',
                          message: _loadError,
                          buttonText: 'Reintentar',
                          onButtonPressed: _loadSpecies,
                        ),
                      )
                    else if (_species.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyStateWidget(
                          icon: Icons.forest_outlined,
                          title: 'No se encontraron especies',
                        ),
                      )
                    else if (visibleSpecies.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyStateWidget(
                          icon: Icons.search_off_rounded,
                          title: _showDiscoveredOnly
                              ? 'Aún no has descubierto especies'
                              : 'No se encontraron especies',
                          message: _showDiscoveredOnly
                              ? 'Tus identificaciones guardadas aparecerán aquí.'
                              : 'Prueba con otro nombre.',
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: 230,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 16,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _SpeciesCard(
                              species: visibleSpecies[index],
                              isUnlocked: _isSpeciesUnlocked(
                                visibleSpecies[index],
                              ),
                              onTap: () =>
                                  _openSpeciesDetails(visibleSpecies[index]),
                            ),
                            childCount: visibleSpecies.length,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!widget.isAuthenticated) _buildLockedOverlay(context),
      ],
    );
  }

  Widget _buildLockedOverlay(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: context.palette.background.withValues(alpha: 0.18),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: AppTheme.cardDecoration(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 38,
                color: context.palette.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Galería bloqueada',
                textAlign: TextAlign.center,
                style: AppTheme.headingStyle(context),
              ),
              const SizedBox(height: 8),
              Text(
                'Inicia sesión para desbloquear tu colección y guardar tus hallazgos.',
                textAlign: TextAlign.center,
                style: AppTheme.bodyStyle(context),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.onLoginRequired,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Iniciar sesión'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: widget.onRegisterRequired,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Crear cuenta'),
              ),
              const SizedBox(height: 8),
              Text(
                'La identificación con cámara está disponible sin iniciar sesión.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeciesCardSkeleton extends StatelessWidget {
  const _SpeciesCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.palette.border),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: SkeletonBlock(width: 24, height: 24, radius: 12),
          ),
          const Spacer(),
          const SkeletonBlock(width: 56, height: 20),
          const SizedBox(height: 8),
          const SkeletonBlock(width: 44, height: 12),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _InfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeciesCard extends StatelessWidget {
  final SpeciesModel species;
  final bool isUnlocked;
  final VoidCallback onTap;

  const _SpeciesCard({
    required this.species,
    required this.isUnlocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.92 + (0.08 * value), child: child),
        );
      },
      child: Material(
        color: isUnlocked ? palette.surface : palette.primarySoft,
        elevation: 2,
        shadowColor: palette.textPrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Container(
                    height: 134,
                    width: double.infinity,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isUnlocked
                          ? palette.primary.withValues(alpha: 0.6)
                          : palette.border,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _SpeciesImage(
                            species: species,
                            width: double.infinity,
                            height: 130,
                            borderRadius: 0,
                            silhouette: !isUnlocked,
                            padding: const EdgeInsets.all(8),
                          ),
                          if (isUnlocked)
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: palette.surface.withValues(
                                    alpha: 0.92,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.eco_rounded,
                                  color: palette.primary,
                                  size: 17,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          species.nameCommon,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          species.nameScientific ??
                              'Especie sin nombre científico',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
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

class _SpeciesImage extends StatefulWidget {
  final SpeciesModel species;
  final double width;
  final double height;
  final double borderRadius;
  final bool silhouette;
  final EdgeInsetsGeometry padding;

  const _SpeciesImage({
    required this.species,
    required this.width,
    required this.height,
    required this.borderRadius,
    this.silhouette = false,
    this.padding = const EdgeInsets.all(6),
  });

  @override
  State<_SpeciesImage> createState() => _SpeciesImageState();
}

class _SpeciesImageState extends State<_SpeciesImage> {
  int _retryCount = 0;

  void _retry() {
    setState(() => _retryCount++);
  }

  /// Devuelve el proveedor de imagen con decodificación reducida.
  /// Se usa ResizeImagePolicy.fit para NO deformar la imagen cuando se
  /// indican ancho y alto a la vez (con cacheWidth + cacheHeight en
  /// Image.network la imagen se decodifica a tamaño exacto y se estira).
  ImageProvider _buildProvider(String url, double dpr) {
    final int? cacheW = widget.width.isFinite
        ? (widget.width * dpr).round()
        : null;
    final int? cacheH = widget.height.isFinite
        ? (widget.height * dpr).round()
        : null;

    final base = NetworkImage(url);
    if (cacheW == null && cacheH == null) return base;

    return ResizeImage(
      base,
      width: cacheW,
      height: cacheH,
      policy: ResizeImagePolicy.fit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final imageUrl = widget.species.imageUrl?.trim();
    final isSmall = widget.height < 64;

    // Mayor contraste para la silueta
    final backgroundColor = widget.silhouette
        ? palette.surfaceMuted
        : palette.surface;

    final dpr = MediaQuery.devicePixelRatioOf(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: backgroundColor,
        padding: widget.padding,
        child: imageUrl == null || imageUrl.isEmpty
            ? Center(
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: isSmall ? 20 : 28,
                  color: palette.textSecondary.withValues(alpha: 0.5),
                ),
              )
            : Image(
                key: ValueKey('${imageUrl}_$_retryCount'),
                image: _buildProvider(imageUrl, dpr),
                fit: BoxFit.contain,
                alignment: Alignment.center,
                isAntiAlias: true,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (frame == null && !wasSynchronouslyLoaded) {
                    return const SizedBox.shrink();
                  }
                  if (!widget.silhouette) return child;
                  final tint = palette.textPrimary;
                  return ColorFiltered(
                    colorFilter: ColorFilter.matrix(<double>[
                      0,
                      0,
                      0,
                      0,
                      tint.r * 255 * 0.15,
                      0,
                      0,
                      0,
                      0,
                      tint.g * 255 * 0.15,
                      0,
                      0,
                      0,
                      0,
                      tint.b * 255 * 0.15,
                      0,
                      0,
                      0,
                      1,
                      0,
                    ]),
                    child: child,
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: SizedBox(
                      width: isSmall ? 16 : 22,
                      height: isSmall ? 16 : 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.primary,
                        value: loadingProgress.expectedTotalBytes == null
                            ? null
                            : loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: isSmall
                        ? Icon(
                            Icons.broken_image_outlined,
                            size: 20,
                            color: palette.textSecondary,
                          )
                        : TextButton.icon(
                            onPressed: _retry,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: Icon(
                              Icons.refresh_rounded,
                              size: 16,
                              color: palette.primary,
                            ),
                            label: Text(
                              'Reintentar',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.primary,
                              ),
                            ),
                          ),
                  );
                },
              ),
      ),
    );
  }
}
