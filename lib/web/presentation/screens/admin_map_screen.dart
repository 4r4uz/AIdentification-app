import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/colors.dart';
import '../../../shared/geo/chile_region.dart';
import '../../../shared/geo/sighting_clusterer.dart';
import '../../../shared/widgets/species_map_bubble.dart';
import '../../data/services/admin_service.dart';
import '../widgets/panel_widgets.dart';

class AdminMapScreen extends StatefulWidget {
  const AdminMapScreen({super.key});

  @override
  State<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends State<AdminMapScreen> {
  static const _allRegionsValue = '__all_regions__';
  static const _all = '__all__';
  static const _noSpecies = 'Sin clasificar';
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

  /// Conserva el mapa al cambiar entre la vista ancha y la angosta.
  final GlobalKey _mapKey = GlobalKey();
  late double _clusterCellSizeKm = SightingClusterer.cellSizeForZoom(4.2);

  List<ChileRegion>? _polygonLayerRegions;
  ChileRegion? _polygonLayerSelectedRegion;
  Widget? _cachedRegionLayer;
  List<ChileRegion> _regions = const [];
  List<Map<String, dynamic>> _detections = const [];
  ChileRegion? _selectedRegion;
  SightingMapDisplayMode _displayMode = SightingMapDisplayMode.grouped;
  String _species = _all;
  String _period = _all;
  LatLng? _userLocation;
  String? _locationMessage;
  Object? _loadError;
  Object? _initializationError;
  bool _isInitializing = true;
  bool _isLoadingDetections = false;
  int _detectionsRequest = 0;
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
      if (!mounted) return;
      setState(() {
        _regions = regions;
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
    final request = ++_detectionsRequest;

    try {
      final detections = await _adminService.getRecentMapDetections(
        regions: _regions,
        region: _selectedRegion,
        nearby: _userLocation,
      );
      if (mounted && request == _detectionsRequest) {
        setState(() => _detections = detections);
      }
    } catch (error) {
      debugPrint('[AdminMapScreen] No se pudieron cargar detecciones: $error');
      if (mounted && request == _detectionsRequest) {
        setState(() => _loadError = error);
      }
    } finally {
      if (mounted && request == _detectionsRequest) {
        setState(() => _isLoadingDetections = false);
      }
    }
  }

  void _selectRegion(String value) {
    final region = value == _allRegionsValue
        ? null
        : _regions.firstWhere((item) => item.name == value);
    setState(() {
      _selectedRegion = region;
      _userLocation = null;
      _locationMessage = region == null ? null : 'Mostrando ${region.name}.';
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
      if (!mounted) return;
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

  void _clearFilters() {
    setState(() {
      _species = _all;
      _period = _all;
    });
    if (_selectedRegion != null) _selectRegion(_allRegionsValue);
  }

  String _speciesOf(SightingMapRecord sighting) {
    final name = sighting.speciesName?.trim() ?? '';
    return name.isEmpty ? _noSpecies : name;
  }

  /// Registros del período, con o sin el filtro de especie.
  List<SightingMapRecord> _visibleSightings({bool ignoreSpecies = false}) {
    final days = int.tryParse(_period);
    final now = DateTime.now();
    final start = days == null
        ? null
        : DateTime(now.year, now.month, now.day - days + 1);
    return _sightingRecords(_detections).where((sighting) {
      final date = sighting.recordedAt;
      if (start != null && (date == null || date.isBefore(start))) {
        return false;
      }
      return ignoreSpecies ||
          _species == _all ||
          _speciesOf(sighting) == _species;
    }).toList();
  }

  List<MapEntry<String, int>> _countBy(
    Iterable<SightingMapRecord> sightings,
    String? Function(SightingMapRecord) nameOf,
  ) {
    final counts = <String, int>{};
    for (final sighting in sightings) {
      final name = nameOf(sighting);
      if (name != null) counts[name] = (counts[name] ?? 0) + 1;
    }
    return counts.entries.toList()..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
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

  List<Marker> _markersFor(List<SightingMapRecord> sightings) {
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
                child: Badge(
                  isLabelVisible: cluster.count > 1,
                  backgroundColor: AppColors.primary,
                  textColor: Colors.white,
                  label: Text('${cluster.count}'),
                  child: SpeciesMapBubble(
                    imageUrl: cluster.imageUrl,
                    speciesName: cluster.speciesName,
                    size: SpeciesMapBubble.sizeForCell(cluster.cellSizeKm),
                  ),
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

  String _dateLabel(DateTime? date) => date == null
      ? 'Fecha no disponible'
      : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';

  void _showDetectionDetails(SightingMapRecord sighting) {
    final region = _regionAt(_regions, sighting.location);
    _showMapDialog(
      title: _speciesOf(sighting),
      children: [
        _DetailLine(
          icon: Icons.calendar_month_outlined,
          text: _dateLabel(sighting.recordedAt),
        ),
        if (region != null)
          _DetailLine(icon: Icons.location_on_outlined, text: region.name),
        _DetailLine(
          icon: Icons.my_location_rounded,
          text:
              '${sighting.location.latitude.toStringAsFixed(5)}, '
              '${sighting.location.longitude.toStringAsFixed(5)}',
        ),
      ],
    );
  }

  void _showClusterDetails(SightingMapCluster cluster) {
    _showMapDialog(
      title: cluster.count == 1
          ? '1 avistamiento en esta zona'
          : '${cluster.count} avistamientos en esta zona',
      children: [
        PanelBarList(
          unit: 'avistamientos',
          entries: [
            for (final group in cluster.speciesGroups)
              PanelBarEntry(group.speciesName ?? _noSpecies, group.count),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Zona aproximada de ${cluster.cellSizeKm.toInt()} km. '
          'Acerca el mapa para ver más detalle.',
          style: AppTheme.bodyStyle(),
        ),
      ],
    );
  }

  void _showMapDialog({required String title, required List<Widget> children}) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        ),
        title: Text(title, style: AppTheme.headingStyle()),
        content: SizedBox(
          width: 340,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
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
    if (_isInitializing) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_initializationError != null) {
      return _MapMessage(
        message: 'No se pudo cargar el mapa de regiones.',
        onRetry: () {
          setState(() {
            _isInitializing = true;
            _initializationError = null;
          });
          unawaited(_initialize());
        },
      );
    }

    final sightings = _visibleSightings();
    final top = [
      const PanelHeader(
        title: 'Mapa de avistamientos',
        subtitle: 'Últimos registros con ubicación GPS',
      ),
      const SizedBox(height: 14),
      _buildToolbar(sightings.length),
      const SizedBox(height: 14),
    ];
    final map = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.divider),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: KeyedSubtree(key: _mapKey, child: _buildMap(sightings)),
      ),
    );
    final summary = _buildSummary(sightings);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 1000 || constraints.maxHeight < 480) {
          return ListView(
            padding: const EdgeInsets.only(right: 10),
            children: [
              ...top,
              SizedBox(height: 420, child: map),
              const SizedBox(height: 14),
              ...summary,
              _buildSource(),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...top,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: map),
                  const SizedBox(width: 14),
                  SizedBox(width: 330, child: ListView(children: summary)),
                ],
              ),
            ),
            _buildSource(),
          ],
        );
      },
    );
  }

  Widget _buildToolbar(int resultCount) {
    const periods = {
      _all: 'Cualquier fecha',
      '7': 'Últimos 7 días',
      '30': 'Últimos 30 días',
      '90': 'Últimos 90 días',
    };
    final speciesNames = _countBy(
      _visibleSightings(ignoreSpecies: true),
      _speciesOf,
    ).map((entry) => entry.key).toList()..sort();
    final region = _selectedRegion;
    final hasFilters = region != null || _species != _all || _period != _all;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PanelFilter<String>(
                label: 'Región',
                icon: Icons.map_outlined,
                value: region?.name ?? _allRegionsValue,
                defaultValue: _allRegionsValue,
                options: {
                  _allRegionsValue: 'Todo Chile',
                  for (final item in _regions) item.name: item.name,
                },
                onChanged: _selectRegion,
              ),
              PanelFilter<String>(
                label: 'Especie',
                icon: Icons.pets_outlined,
                value: _species,
                defaultValue: _all,
                options: {
                  _all: 'Todas las especies',
                  for (final name in speciesNames) name: name,
                },
                onChanged: (value) => setState(() => _species = value),
              ),
              PanelFilter<String>(
                label: 'Fecha',
                icon: Icons.calendar_month_outlined,
                value: _period,
                defaultValue: _all,
                options: periods,
                onChanged: (value) => setState(() => _period = value),
              ),
              SegmentedButton<SightingMapDisplayMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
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
                    value: SightingMapDisplayMode.grouped,
                    icon: Icon(Icons.bubble_chart_outlined, size: 17),
                    label: Text('Agrupados'),
                  ),
                  ButtonSegment(
                    value: SightingMapDisplayMode.individual,
                    icon: Icon(Icons.location_on_outlined, size: 17),
                    label: Text('Individuales'),
                  ),
                ],
                selected: {_displayMode},
                onSelectionChanged: (selection) =>
                    setState(() => _displayMode = selection.first),
              ),
              TextButton.icon(
                onPressed: _isLocating ? null : _locateUser,
                icon: _isLocating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 17),
                label: const Text('Mi ubicación'),
              ),
              if (hasFilters)
                TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Limpiar todo'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            [
              if (!_isLoadingDetections)
                resultCount == 1
                    ? '1 avistamiento en el mapa'
                    : '$resultCount avistamientos en el mapa',
              ?_locationMessage,
            ].join(' · '),
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSummary(List<SightingMapRecord> sightings) {
    final bySpecies = _countBy(
      _visibleSightings(ignoreSpecies: true),
      _speciesOf,
    );
    final byRegion = _countBy(
      sightings,
      (sighting) => _regionAt(_regions, sighting.location)?.name,
    );
    const empty = 'Sin avistamientos con estos filtros.';

    return [
      PanelCard(
        title: 'Por especie',
        subtitle: 'Presiona una para filtrar',
        child: PanelBarList(
          unit: 'avistamientos',
          emptyMessage: empty,
          entries: [
            for (final entry in bySpecies.take(5))
              PanelBarEntry(
                entry.key,
                entry.value,
                onTap: () => setState(
                  () => _species = _species == entry.key ? _all : entry.key,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      PanelCard(
        title: 'Por región',
        subtitle: 'Presiona una para acercar el mapa',
        child: PanelBarList(
          unit: 'avistamientos',
          emptyMessage: empty,
          entries: [
            for (final entry in byRegion.take(5))
              PanelBarEntry(
                entry.key,
                entry.value,
                onTap: () => _selectRegion(entry.key),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      PanelCard(
        title: 'Más recientes',
        subtitle: 'Presiona uno para verlo en el mapa',
        child: sightings.isEmpty
            ? Text(empty, style: AppTheme.bodyStyle())
            : Column(
                children: [
                  for (final sighting in sightings.take(5))
                    _RecentSighting(
                      name: _speciesOf(sighting),
                      detail: _dateLabel(sighting.recordedAt),
                      onTap: () {
                        if (_mapReady) {
                          _mapController.move(sighting.location, 11);
                        }
                      },
                    ),
                ],
              ),
      ),
      const SizedBox(height: 14),
    ];
  }

  Widget _buildSource() {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: () async {
          await launchUrl(
            Uri.https('www.geoboundaries.org', '/'),
            mode: LaunchMode.externalApplication,
          );
        },
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Límites regionales: geoBoundaries / BCN Chile (CC BY 3.0 IGO)',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ),
      ),
    );
  }

  /// Mapa en grises. En el tema oscuro se invierte para no encandilar.
  List<double> _tileColors() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scale = dark ? -0.8 : 1.0;
    final row = <double>[
      0.2126 * scale,
      0.7152 * scale,
      0.0722 * scale,
      0,
      dark ? 225 : 0,
    ];
    return [...row, ...row, ...row, 0, 0, 0, 1, 0];
  }

  Widget _buildMap(List<SightingMapRecord> sightings) {
    final markers = _markersFor(sightings);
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
              colorFilter: ColorFilter.matrix(_tileColors()),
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
                      'No hay avistamientos con ubicación para estos filtros.',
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

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _RecentSighting extends StatelessWidget {
  const _RecentSighting({
    required this.name,
    required this.detail,
    required this.onTap,
  });

  final String name;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
            Text(detail, style: AppTheme.bodyStyle()),
          ],
        ),
      ),
    );
  }
}
