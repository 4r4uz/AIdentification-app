import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/colors.dart';
import '../../../shared/geo/chile_region.dart';
import '../../../shared/geo/sighting_clusterer.dart';
import '../../../shared/widgets/species_map_bubble.dart';
import '../../data/services/admin_service.dart';

class AdminMapScreen extends StatefulWidget {
  const AdminMapScreen({super.key});

  @override
  State<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends State<AdminMapScreen> {
  static const _allRegionsValue = '__all_regions__';
  static const _chileCenter = LatLng(-35.6, -71.5);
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

  final AdminService _adminService = AdminService();
  final MapController _mapController = MapController();
  late double _clusterCellSizeKm = SightingClusterer.cellSizeForZoom(4.2);

  List<ChileRegion>? _polygonLayerRegions;
  ChileRegion? _polygonLayerSelectedRegion;
  Widget? _cachedRegionLayer;
  List<ChileRegion> _regions = const [];
  List<Map<String, dynamic>> _detections = const [];
  ChileRegion? _selectedRegion;
  SightingMapDisplayMode _displayMode = SightingMapDisplayMode.grouped;
  LatLng? _userLocation;
  String? _locationMessage;
  Object? _loadError;
  Object? _initializationError;
  bool _isInitializing = true;
  bool _isLoadingDetections = false;
  bool _isLocating = false;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      final regions = await ChileRegion.loadAll();
      Position? position;
      String? locationMessage;
      try {
        position = await _requestUserPosition();
      } catch (error) {
        debugPrint('[AdminMapScreen] No se obtuvo la ubicación: $error');
        locationMessage = _locationFailureMessage(error);
      }

      final location = position == null
          ? null
          : LatLng(position.latitude, position.longitude);
      final region = location == null ? null : _regionAt(regions, location);
      if (location != null && region == null) {
        locationMessage =
            'No se encontró una región de Chile en esa ubicación. '
            'Mostrando el país completo.';
      } else if (region != null) {
        locationMessage = 'Ubicación detectada: ${region.name}.';
      }

      if (!mounted) return;
      setState(() {
        _regions = regions;
        _selectedRegion = region;
        _userLocation = region == null ? null : location;
        _locationMessage = locationMessage;
        _isInitializing = false;
      });
      await _loadDetections();
    } catch (error) {
      debugPrint('[AdminMapScreen] No se pudo inicializar el mapa: $error');
      if (!mounted) return;
      setState(() {
        _initializationError = error;
        _isInitializing = false;
      });
    }
  }

  Future<Position> _requestUserPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError(
        'Activa los servicios de ubicación para centrar el mapa.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Sin permiso de ubicación. Puedes elegir una región manualmente.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 10),
      ),
    );
  }

  String _locationFailureMessage(Object error) {
    if (error is StateError) return error.message.toString();
    return 'No se pudo obtener la ubicación. '
        'Mostrando Chile completo; puedes elegir una región.';
  }

  ChileRegion? _regionAt(List<ChileRegion> regions, LatLng point) {
    for (final region in regions) {
      if (region.contains(point)) return region;
    }
    return null;
  }

  Future<void> _loadDetections() async {
    if (_regions.isEmpty || !mounted) return;
    setState(() {
      _isLoadingDetections = true;
      _loadError = null;
      _detections = const [];
    });

    try {
      final detections = await _adminService.getRecentMapDetections(
        regions: _regions,
        region: _selectedRegion,
        nearby: _userLocation,
      );
      if (mounted) setState(() => _detections = detections);
    } catch (error) {
      debugPrint('[AdminMapScreen] No se pudieron cargar detecciones: $error');
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _isLoadingDetections = false);
    }
  }

  void _selectRegion(String? value) {
    if (value == null) return;
    final region = value == _allRegionsValue
        ? null
        : _regions.firstWhere((item) => item.name == value);
    setState(() {
      _selectedRegion = region;
      _userLocation = null;
      _locationMessage = region == null
          ? 'Mostrando Chile completo.'
          : 'Filtrando avistamientos en ${region.name}.';
    });
    _moveToSelectedArea();
    unawaited(_loadDetections());
  }

  Future<void> _locateUser() async {
    if (_isLocating) return;
    setState(() {
      _isLocating = true;
      _locationMessage = 'Buscando tu ubicación…';
    });

    try {
      final position = await _requestUserPosition();
      final location = LatLng(position.latitude, position.longitude);
      final region = _regionAt(_regions, location);
      setState(() {
        _selectedRegion = region;
        _userLocation = region == null ? null : location;
        _locationMessage = region == null
            ? 'No se encontró una región de Chile en esa ubicación. '
                  'Mostrando el país completo.'
            : 'Ubicación detectada: ${region.name}.';
      });
      if (region == null) {
        _moveToSelectedArea();
      } else if (_mapReady) {
        _mapController.move(location, 8);
      }
      await _loadDetections();
    } catch (error) {
      debugPrint('[AdminMapScreen] No se pudo actualizar la ubicación: $error');
      if (mounted) {
        setState(() => _locationMessage = _locationFailureMessage(error));
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _moveToSelectedArea() {
    if (!_mapReady) return;
    _mapController.move(
      _selectedRegion?.center ?? _chileCenter,
      _selectedRegion == null ? 4.2 : 6.5,
    );
  }

  void _onMapPositionChanged(MapCamera camera, bool _) {
    final cellSize = SightingClusterer.cellSizeForZoom(camera.zoom);
    if (cellSize == _clusterCellSizeKm) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || cellSize == _clusterCellSizeKm) return;
      setState(() => _clusterCellSizeKm = cellSize);
    });
  }

  List<SightingMapRecord> _sightingRecords(
    List<Map<String, dynamic>> detections,
  ) {
    return detections
        .map((detection) {
          final latitude = (detection['location_lat'] as num?)?.toDouble();
          final longitude = (detection['location_lng'] as num?)?.toDouble();
          if (latitude == null ||
              longitude == null ||
              !latitude.isFinite ||
              !longitude.isFinite ||
              latitude < -90 ||
              latitude > 90 ||
              longitude < -180 ||
              longitude > 180) {
            return null;
          }

          final rawSpeciesId = detection['species_id'];
          final rawDate = detection['created_at']?.toString();
          return SightingMapRecord(
            id: detection['id']?.toString() ?? '',
            location: LatLng(latitude, longitude),
            speciesId: rawSpeciesId is num ? rawSpeciesId.toInt() : null,
            speciesName: detection['species_name']?.toString(),
            imageUrl: detection['image_url']?.toString(),
            recordedAt: rawDate == null
                ? null
                : DateTime.tryParse(rawDate)?.toLocal(),
          );
        })
        .whereType<SightingMapRecord>()
        .toList();
  }

  List<Marker> _markersFor(List<Map<String, dynamic>> detections) {
    final sightings = _sightingRecords(detections);
    if (_displayMode == SightingMapDisplayMode.grouped) {
      return SightingClusterer.cluster(
            sightings,
            cellSizeKm: _clusterCellSizeKm,
          )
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

    return sightings
        .map(
          (sighting) => Marker(
            point: sighting.location,
            width: 32,
            height: 38,
            child: GestureDetector(
              onTap: () => _showDetectionDetails(sighting),
              child: Icon(
                Icons.location_on,
                color: AppColors.primary,
                size: 32,
                shadows: const [Shadow(color: Colors.white, blurRadius: 3)],
              ),
            ),
          ),
        )
        .toList();
  }

  void _showDetectionDetails(SightingMapRecord sighting) {
    final date = sighting.recordedAt;
    final dateText = date == null
        ? 'Fecha no disponible'
        : '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/${date.year}';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sighting.speciesName ?? 'Especie no clasificada'),
        content: Text('Identificación individual · $dateText'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _showClusterDetails(SightingMapCluster cluster) {
    final speciesNames = cluster.speciesGroups
        .map((group) => group.speciesName)
        .whereType<String>()
        .toSet()
        .join(', ');
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(cluster.speciesName ?? 'Avistamientos'),
        content: Text(
          '${speciesNames.isEmpty ? '' : '$speciesNames · '}'
          'Zona aproximada · celdas de ${cluster.cellSizeKm.toInt()} km.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  List<Polygon> _regionPolygons() {
    return [
      for (final region in _regions)
        for (final polygon in region.displayPolygons)
          if (polygon.isNotEmpty && _openRing(polygon.first).length >= 3)
            Polygon(
              points: _openRing(polygon.first),
              holePointsList: [
                for (final hole in polygon.skip(1))
                  if (_openRing(hole).length >= 3) _openRing(hole),
              ],
              color: identical(region, _selectedRegion)
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : null,
              borderColor: identical(region, _selectedRegion)
                  ? AppColors.primary
                  : AppColors.textMuted.withValues(alpha: 0.65),
              borderStrokeWidth: identical(region, _selectedRegion) ? 2 : 1,
            ),
    ];
  }

  Widget _regionPolygonLayer() {
    if (_cachedRegionLayer != null &&
        identical(_polygonLayerRegions, _regions) &&
        identical(_polygonLayerSelectedRegion, _selectedRegion)) {
      return _cachedRegionLayer!;
    }

    _polygonLayerRegions = _regions;
    _polygonLayerSelectedRegion = _selectedRegion;
    return _cachedRegionLayer = PolygonLayer(
      polygons: _regionPolygons(),
      drawInSingleWorld: true,
      polygonLabels: false,
      simplificationTolerance: 1,
    );
  }

  List<LatLng> _openRing(List<LatLng> ring) {
    if (ring.length > 1 && ring.first == ring.last) {
      return ring.sublist(0, ring.length - 1);
    }
    return ring;
  }

  LatLng get _initialCenter =>
      _userLocation ?? _selectedRegion?.center ?? _chileCenter;

  double get _initialZoom => _userLocation != null
      ? 8
      : _selectedRegion == null
      ? 4.2
      : 6.5;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mapa de avistamientos',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Explora los registros por ubicación y región.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        InkWell(
          onTap: () async {
            await launchUrl(
              Uri.https('www.geoboundaries.org', '/'),
              mode: LaunchMode.externalApplication,
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Límites regionales: geoBoundaries / BCN Chile (CC BY 3.0 IGO)',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_isInitializing && _initializationError == null)
          Row(
            children: [
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedRegion?.name ?? _allRegionsValue,
                    isExpanded: true,
                    borderRadius: BorderRadius.circular(12),
                    items: [
                      const DropdownMenuItem(
                        value: _allRegionsValue,
                        child: Text('Todo Chile'),
                      ),
                      for (final region in _regions)
                        DropdownMenuItem(
                          value: region.name,
                          child: Text(
                            region.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _selectRegion,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Centrar en mi ubicación',
                onPressed: _isLocating ? null : _locateUser,
                icon: _isLocating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ],
          ),
        if (!_isInitializing && _initializationError == null) ...[
          const SizedBox(height: 8),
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
          const SizedBox(height: 4),
          Text(
            _displayMode == SightingMapDisplayMode.grouped
                ? 'Zonas aproximadas · '
                      '${_clusterCellSizeKm.toInt()} km según zoom'
                : 'Puntos individuales',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
        if (_locationMessage != null && !_isInitializing) ...[
          const SizedBox(height: 4),
          Text(
            _locationMessage!,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: _isInitializing
                ? const Center(child: CircularProgressIndicator())
                : _initializationError != null
                ? _MapMessage(
                    message: 'No se pudo cargar el mapa de regiones.',
                    onRetry: () {
                      setState(() {
                        _isInitializing = true;
                        _initializationError = null;
                      });
                      unawaited(_initialize());
                    },
                  )
                : _buildMap(),
          ),
        ),
      ],
    );
  }

  Widget _buildMap() {
    final markers = _markersFor(_detections);
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _initialCenter,
            initialZoom: _initialZoom,
            minZoom: 3.5,
            maxZoom: 16,
            backgroundColor: AppColors.surface,
            backgroundGridOptions: null,
            cameraConstraint: CameraConstraint.containCenter(
              bounds: _chileMapBounds,
            ),
            onPositionChanged: _onMapPositionChanged,
            onMapReady: () => _mapReady = true,
          ),
          children: [
            ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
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
              ]),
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
                      width: 38,
                      height: 38,
                      child: Icon(
                        Icons.my_location,
                        color: AppColors.accentMagenta,
                        size: 30,
                        shadows: const [
                          Shadow(color: Colors.white, blurRadius: 4),
                        ],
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
        if (_isLoadingDetections)
          Positioned(
            top: 12,
            right: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.94),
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
              message: 'No se pudieron cargar los avistamientos.',
              onRetry: () => unawaited(_loadDetections()),
            ),
          ),
        if (!_isLoadingDetections && _loadError == null && markers.isEmpty)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Text(
                      'No hay avistamientos recientes con ubicación en esta zona.',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface.withValues(alpha: 0.96),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Reintentar')),
            ],
          ),
        ),
      ),
    );
  }
}
