import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/features/gallery/data/models/species_model.dart';
import '/shared/geo/chile_region.dart';
import '/shared/geo/sighting_clusterer.dart';
import '/shared/widgets/species_map_bubble.dart';

class SightingsMapScreen extends StatefulWidget {
  const SightingsMapScreen({
    required this.isActive,
    required this.isAuthenticated,
    required this.onLoginRequired,
    required this.onRegisterRequired,
    super.key,
  });

  final bool isActive;
  final bool isAuthenticated;
  final Future<void> Function() onLoginRequired;
  final Future<void> Function() onRegisterRequired;

  @override
  State<SightingsMapScreen> createState() => _SightingsMapScreenState();
}

class _SightingsMapScreenState extends State<SightingsMapScreen>
    with SingleTickerProviderStateMixin {
  static const _allChile = '__all_chile__';
  static const _defaultCenter = LatLng(-35.6, -71.5);
  static const _defaultZoom = 4.2;

  late final AnimationController _locationPulseController;
  late final Animation<double> _locationPulseAnimation;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) unawaited(_loadData());
    _locationPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _locationPulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _locationPulseController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _locationPulseController.dispose();
    _loadGeneration++;
    super.dispose();
  }

  static final _chileMapBounds = LatLngBounds(
    LatLng(
      ChileRegion.chileBounds.minLatitude,
      ChileRegion.chileBounds.minLongitude,
    ),
    LatLng(
      ChileRegion.chileBounds.maxLatitude,
      ChileRegion.chileBounds.maxLongitude,
    ),
  );
  static const _grayscaleMatrix = <double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  final MapController _mapController = MapController();
  late double _clusterCellSizeKm = SightingClusterer.cellSizeForZoom(
    _defaultZoom,
  );
  List<ChileRegion>? _polygonLayerRegions;
  ChileRegion? _polygonLayerSelectedRegion;
  Color? _polygonLayerPrimary;
  Color? _polygonLayerOutline;
  Widget? _cachedRegionLayer;
  List<ChileRegion> _regions = const [];
  List<SightingMapRecord> _sightings = const [];
  Map<int, SpeciesModel> _speciesById = const {};
  ChileRegion? _selectedRegion;
  SightingMapDisplayMode _displayMode = SightingMapDisplayMode.grouped;
  LatLng? _userLocation;
  bool _isLoading = false;
  bool _mapReady = false;
  Object? _loadError;
  int _loadGeneration = 0;
  String? _locationMessage;

  @override
  void didUpdateWidget(covariant SightingsMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive &&
        (!oldWidget.isActive ||
            oldWidget.isAuthenticated != widget.isAuthenticated)) {
      unawaited(_loadData());
    }
  }

  Future<void> _loadData() async {
    final generation = ++_loadGeneration;
    setState(() {
      _isLoading = true;
      _loadError = null;
      _locationMessage = null;
    });

    try {
      var regions = _regions;
      if (regions.isEmpty) {
        regions = await ChileRegion.loadAll();
        if (!mounted || generation != _loadGeneration) return;
        setState(() => _regions = regions);
      }
      final userId = widget.isAuthenticated
          ? ServiceLocator.auth.currentUser?.id
          : null;
      final rows = userId == null
          ? <Map<String, dynamic>>[]
          : await ServiceLocator.detection.getUserMapDetections(userId);
      var speciesById = _speciesById;
      if (rows.isNotEmpty && speciesById.isEmpty) {
        final species = await ServiceLocator.species.getAllSpecies();
        speciesById = {for (final item in species) item.id: item};
      }
      final sightings = rows
          .map((row) => _mapRecord(row, speciesById))
          .whereType<SightingMapRecord>()
          .toList();

      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _regions = regions;
        _speciesById = speciesById;
        _sightings = sightings;
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('[SightingsMap] Error cargando mapa: $error\n$stackTrace');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  SightingMapRecord? _mapRecord(
    Map<String, dynamic> row,
    Map<int, SpeciesModel> speciesById,
  ) {
    final id = row['id']?.toString();
    final latitude = (row['location_lat'] as num?)?.toDouble();
    final longitude = (row['location_lng'] as num?)?.toDouble();
    if (id == null ||
        latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return null;
    }

    final speciesValue = row['species_id'];
    final speciesId = speciesValue is num ? speciesValue.toInt() : null;
    final species = speciesId == null ? null : speciesById[speciesId];
    final rawDate = row['created_at']?.toString();
    return SightingMapRecord(
      id: id,
      location: LatLng(latitude, longitude),
      speciesId: speciesId,
      speciesName: species?.nameCommon,
      imageUrl: species?.imageUrl,
      recordedAt: rawDate == null
          ? null
          : DateTime.tryParse(rawDate)?.toLocal(),
    );
  }

  List<SightingMapRecord>? _cachedVisible;
  List<SightingMapRecord>? _visibleSource;
  List<ChileRegion>? _visibleRegions;
  ChileRegion? _visibleRegion;
  List<Marker>? _cachedMarkers;
  List<SightingMapRecord>? _markerSource;
  SightingMapDisplayMode? _markerMode;
  double? _markerCellSize;
  Color? _markerColor;

  List<SightingMapRecord> get _visibleSightings {
    if (_cachedVisible != null &&
        identical(_visibleSource, _sightings) &&
        identical(_visibleRegions, _regions) &&
        identical(_visibleRegion, _selectedRegion)) {
      return _cachedVisible!;
    }
    final selected = _selectedRegion;
    final visible = _sightings
        .where((sighting) {
          if (selected != null) return selected.contains(sighting.location);
          return findChileRegionContaining(sighting.location, _regions) != null;
        })
        .toList(growable: false);
    _visibleSource = _sightings;
    _visibleRegions = _regions;
    _visibleRegion = selected;
    return _cachedVisible = visible;
  }

  void _selectRegion(String? name) {
    ChileRegion? region;
    if (name != _allChile) {
      for (final item in _regions) {
        if (item.name == name) {
          region = item;
          break;
        }
      }
    }
    setState(() {
      _selectedRegion = region;
      _locationMessage = null;
    });

    if (!_mapReady) return;
    if (region == null) {
      _mapController.move(_defaultCenter, _defaultZoom);
    } else {
      _mapController.move(region.center, 6);
    }
  }

  Future<void> _centerOnUser() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationMessage('Activa la ubicación del dispositivo.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _showLocationMessage('Permiso de ubicación denegado.');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _showLocationSettingsMessage();
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      final region = _regionAt(point);
      if (region == null) {
        _showLocationMessage('Tu ubicación está fuera de Chile.');
        return;
      }

      setState(() {
        _userLocation = point;
        _selectedRegion = region;
        _locationMessage = null;
      });
      _mapController.move(point, 8);
    } on TimeoutException {
      _showLocationMessage('No se pudo obtener la ubicación a tiempo.');
    } catch (error, stackTrace) {
      debugPrint(
        '[SightingsMap] Error obteniendo ubicación: $error\n$stackTrace',
      );
      _showLocationMessage('No se pudo obtener la ubicación.');
    }
  }

  ChileRegion? _regionAt(LatLng point) =>
      findChileRegionContaining(point, _regions);

  void _onMapPositionChanged(MapCamera camera, bool _) {
    final cellSize = SightingClusterer.cellSizeForZoom(camera.zoom);
    if (cellSize == _clusterCellSizeKm) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || cellSize == _clusterCellSizeKm) return;
      setState(() => _clusterCellSizeKm = cellSize);
    });
  }

  void _showLocationMessage(String message) {
    if (!mounted) return;
    setState(() => _locationMessage = message);
  }

  void _showLocationSettingsMessage() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Activa el permiso de ubicación en Ajustes.'),
        action: SnackBarAction(
          label: 'Ajustes',
          onPressed: () => Geolocator.openAppSettings(),
        ),
      ),
    );
  }

  Widget _regionPolygonLayer() {
    final primary = context.palette.primary;
    final outline = context.palette.textSecondary;
    if (_cachedRegionLayer != null &&
        identical(_polygonLayerRegions, _regions) &&
        identical(_polygonLayerSelectedRegion, _selectedRegion) &&
        _polygonLayerPrimary == primary &&
        _polygonLayerOutline == outline) {
      return _cachedRegionLayer!;
    }

    final polygons = <Polygon>[];
    for (final region in _regions) {
      final selected = region == _selectedRegion;
      for (final polygon in region.displayPolygons) {
        if (polygon.isEmpty || polygon.first.length < 3) continue;
        polygons.add(
          Polygon(
            points: polygon.first,
            holePointsList: polygon.skip(1).toList(),
            color: selected
                ? primary.withValues(alpha: 0.12)
                : Colors.transparent,
            borderColor: selected ? primary : outline.withValues(alpha: 0.55),
            borderStrokeWidth: selected ? 1.5 : 0.7,
          ),
        );
      }
    }
    _polygonLayerRegions = _regions;
    _polygonLayerSelectedRegion = _selectedRegion;
    _polygonLayerPrimary = primary;
    _polygonLayerOutline = outline;
    return _cachedRegionLayer = PolygonLayer(
      polygons: polygons,
      drawInSingleWorld: true,
      polygonLabels: false,
      simplificationTolerance: 1,
    );
  }

  List<Marker> _markers() {
    final visible = _visibleSightings;
    final color = context.palette.textPrimary;
    if (_cachedMarkers != null &&
        identical(_markerSource, visible) &&
        _markerMode == _displayMode &&
        _markerCellSize == _clusterCellSizeKm &&
        _markerColor == color) {
      return _cachedMarkers!;
    }
    _markerSource = visible;
    _markerMode = _displayMode;
    _markerCellSize = _clusterCellSizeKm;
    _markerColor = color;
    if (_displayMode == SightingMapDisplayMode.grouped) {
      return _cachedMarkers =
          SightingClusterer.cluster(visible, cellSizeKm: _clusterCellSizeKm)
              .map(
                (cluster) => Marker(
                  point: cluster.location,
                  width: SpeciesMapBubble.sizeForCell(cluster.cellSizeKm) + 4,
                  height: SpeciesMapBubble.sizeForCell(cluster.cellSizeKm) + 4,
                  child: GestureDetector(
                    onTap: () => _showClusterDetails(cluster),
                    child: SpeciesMapBubble(
                      imageUrl: cluster.imageUrl,
                      speciesName: cluster.speciesName,
                      size: SpeciesMapBubble.sizeForCell(cluster.cellSizeKm),
                    ),
                  ),
                ),
              )
              .toList();
    }

    return _cachedMarkers = visible.map((sighting) {
      return Marker(
        point: sighting.location,
        width: 40,
        height: 40,
        child: GestureDetector(
          onTap: () => _showDetectionDetails(sighting),
          child: Icon(
            Icons.location_on,
            color: context.palette.textPrimary,
            size: 34,
            shadows: const [Shadow(color: Colors.white, blurRadius: 4)],
          ),
        ),
      );
    }).toList();
  }

  void _showDetectionDetails(SightingMapRecord sighting) {
    final date = sighting.recordedAt;
    final dateText = date == null
        ? 'Avistamiento guardado'
        : 'Registrado el ${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/${date.year}';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(Icons.pets_outlined, color: context.palette.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sighting.speciesName ?? 'Avistamiento',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(dateText),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showClusterDetails(SightingMapCluster cluster) {
    final otherSpecies = cluster.speciesGroups
        .skip(1)
        .map((group) => group.speciesName)
        .whereType<String>()
        .toSet()
        .join(', ');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              SpeciesMapBubble(
                imageUrl: cluster.imageUrl,
                speciesName: cluster.speciesName,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cluster.speciesName ?? 'Avistamientos',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      [
                        if (otherSpecies.isNotEmpty) otherSpecies,
                        'Zona aproximada · celdas de '
                            '${cluster.cellSizeKm.toInt()} km',
                      ].join(' · '),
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

  @override
  Widget build(BuildContext context) {
    final regionValue = _selectedRegion?.name ?? _allChile;
    final safeArea = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: context.palette.background,
      body: Stack(
        children: [
          Positioned.fill(
            bottom: 160,
            child: _regions.isEmpty && _loadError != null
                ? _buildLoadError()
                : _buildMap(),
          ),
          Positioned(
            top: safeArea.top + 8,
            left: 16,
            right: 16,
            child: Material(
              color: context.palette.surface.withValues(alpha: 0.97),
              elevation: 3,
              shadowColor: Colors.black.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Mis avistamientos',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Centrar en mi ubicación',
                          onPressed: _regions.isEmpty ? null : _centerOnUser,
                          icon: const Icon(Icons.my_location_rounded),
                        ),
                        IconButton(
                          tooltip: 'Actualizar mapa',
                          onPressed: _isLoading
                              ? null
                              : () => unawaited(_loadData()),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: regionValue,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: _allChile,
                          child: Text('Todo Chile'),
                        ),
                        ..._regions.map(
                          (region) => DropdownMenuItem(
                            value: region.name,
                            child: Text(region.name),
                          ),
                        ),
                      ],
                      onChanged: _regions.isEmpty ? null : _selectRegion,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: safeArea.bottom + 12,
            child: Material(
              color: context.palette.surface.withValues(alpha: 0.97),
              elevation: 3,
              shadowColor: Colors.black.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SegmentedButton<SightingMapDisplayMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: SightingMapDisplayMode.grouped,
                          icon: Icon(Icons.grid_view_outlined),
                          label: Text('Agrupadas'),
                        ),
                        ButtonSegment(
                          value: SightingMapDisplayMode.individual,
                          icon: Icon(Icons.location_on_outlined),
                          label: Text('Individuales'),
                        ),
                      ],
                      selected: {_displayMode},
                      onSelectionChanged: (selection) {
                        setState(() => _displayMode = selection.first);
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _displayMode == SightingMapDisplayMode.grouped
                          ? 'Zonas aproximadas · '
                                '${_clusterCellSizeKm.toInt()} km según zoom'
                          : 'Solo tus registros',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: context.palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final markers = _markers();
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _selectedRegion?.center ?? _defaultCenter,
            initialZoom: _selectedRegion == null ? _defaultZoom : 6,
            minZoom: 3.5,
            maxZoom: 16,
            backgroundColor: context.palette.background,
            backgroundGridOptions: null,
            cameraConstraint: CameraConstraint.containCenter(
              bounds: _chileMapBounds,
            ),
            onPositionChanged: _onMapPositionChanged,
            onMapReady: () {
              _mapReady = true;
              if (_selectedRegion case final region?) {
                _mapController.move(region.center, 6);
              }
            },
          ),
          children: [
            ColorFiltered(
              colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
              child: TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.aidentification_app',
                tileBounds: _chileMapBounds,
                minZoom: 3.5,
                maxZoom: 16,
                keepBuffer: 1,
                panBuffer: 1,
                tileDisplay: const TileDisplay.instantaneous(),
              ),
            ),
            _regionPolygonLayer(),
            if (markers.isNotEmpty || _userLocation != null)
              MarkerLayer(
                markers: [
                  ...markers,
                  if (_userLocation case final location?)
                    Marker(
                      point: location,
                      width: 70,
                      height: 70,
                      child: _LocationPulseMarker(
                        animation: _locationPulseAnimation,
                        primaryColor: context.palette.primary,
                      ),
                    ),
                ],
              ),
            SimpleAttributionLayer.singleLink(
              text: '© OpenStreetMap contributors',
              onTap: () async {
                await launchUrl(
                  Uri.https('www.openstreetmap.org', '/copyright'),
                  mode: LaunchMode.externalApplication,
                );
              },
            ),
          ],
        ),
        if (_visibleSightings.isEmpty && !_isLoading)
          Positioned(
            top: 154,
            left: 16,
            right: 16,
            child: _EmptyMapMessage(
              isAuthenticated: widget.isAuthenticated,
              onLogin: widget.onLoginRequired,
              onRegister: widget.onRegisterRequired,
            ),
          ),
        if (_isLoading)
          Positioned(
            top: 12,
            right: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.palette.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        if (_loadError != null)
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: _MapMessage(
              message: 'No se pudo cargar el mapa.',
              actionLabel: 'Reintentar',
              onAction: () => unawaited(_loadData()),
            ),
          ),
        if (!_isLoading && _loadError == null && markers.isEmpty)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: _EmptyMapMessage(
              isAuthenticated: widget.isAuthenticated,
              onLogin: widget.onLoginRequired,
              onRegister: widget.onRegisterRequired,
            ),
          ),
        if (_locationMessage case final message?)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: IgnorePointer(child: _MapMessage(message: message)),
          ),
      ],
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: _MapMessage(
        message: 'No se pudo cargar el mapa.',
        actionLabel: 'Reintentar',
        onAction: () => unawaited(_loadData()),
      ),
    );
  }
}

class _EmptyMapMessage extends StatelessWidget {
  const _EmptyMapMessage({
    required this.isAuthenticated,
    required this.onLogin,
    required this.onRegister,
  });

  final bool isAuthenticated;
  final Future<void> Function() onLogin;
  final Future<void> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isAuthenticated
                  ? 'Sin avistamientos con ubicación.'
                  : 'Inicia sesión para ver tus avistamientos.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (!isAuthenticated) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: onLogin,
                    child: const Text('Iniciar sesión'),
                  ),
                  TextButton(
                    onPressed: onRegister,
                    child: const Text('Crear cuenta'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}

/// Marcador de ubicación con anillos concéntricos animados (pulso).
class _LocationPulseMarker extends StatelessWidget {
  final Animation<double> animation;
  final Color primaryColor;

  const _LocationPulseMarker({
    required this.animation,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final ringSize = 32 + (40 * animation.value);
        final ringAlpha = (0.5 * (1.0 - animation.value)).clamp(0.0, 1.0);
        return Stack(
          alignment: Alignment.center,
          children: [
            // Anillos concéntricos que se expanden y desvanecen.
            for (var i = 0; i < 3; i++)
              Container(
                width: ringSize * (1.0 + i * 0.35),
                height: ringSize * (1.0 + i * 0.35),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primaryColor.withValues(
                      alpha: ringAlpha * (0.7 - i * 0.15),
                    ),
                    width: 2,
                  ),
                ),
              ),
            // Icono de ubicación centrado.
            Icon(
              Icons.my_location,
              color: primaryColor,
              size: 28,
              shadows: const [Shadow(color: Colors.white, blurRadius: 4)],
            ),
          ],
        );
      },
    );
  }
}
