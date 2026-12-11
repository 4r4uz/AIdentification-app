import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/colors.dart';
import '../../data/services/admin_service.dart';

class AdminMapScreen extends StatefulWidget {
  const AdminMapScreen({super.key});

  @override
  State<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends State<AdminMapScreen> {
  final AdminService _adminService = AdminService();
  late Future<List<Map<String, dynamic>>> _detectionsFuture;

  @override
  void initState() {
    super.initState();
    _detectionsFuture = _adminService.getRecentMapDetections();
  }

  void _loadDetections() {
    setState(() {
      _detectionsFuture = _adminService.getRecentMapDetections();
    });
  }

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
          'Ubicaciones de los últimos 100 registros',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _detectionsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _MapMessage(
                    message: 'No se pudieron cargar los avistamientos.',
                    onRetry: _loadDetections,
                  );
                }

                final markers = _markersFor(snapshot.data ?? const []);
                final center = _centerFor(markers);
                return Stack(
                  children: [
                    FlutterMap(
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: markers.isEmpty ? 2 : 5,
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
                            userAgentPackageName:
                                'com.example.aidentification_app',
                          ),
                        ),
                        if (markers.isNotEmpty) MarkerLayer(markers: markers),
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
                    if (markers.isEmpty)
                      Positioned(
                        top: 16,
                        left: 16,
                        right: 16,
                        child: IgnorePointer(
                          child: Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.surface.withValues(
                                  alpha: 0.94,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Text(
                                  'Aún no hay avistamientos con ubicación.',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  List<Marker> _markersFor(List<Map<String, dynamic>> detections) {
    return detections
        .map((detection) {
          final latitude = (detection['location_lat'] as num?)?.toDouble();
          final longitude = (detection['location_lng'] as num?)?.toDouble();
          if (latitude == null ||
              longitude == null ||
              latitude < -90 ||
              latitude > 90 ||
              longitude < -180 ||
              longitude > 180) {
            return null;
          }
          return Marker(
            point: LatLng(latitude, longitude),
            width: 32,
            height: 38,
            child: Icon(
              Icons.location_on,
              color: AppColors.primary,
              size: 32,
              shadows: const [Shadow(color: Colors.white, blurRadius: 3)],
            ),
          );
        })
        .whereType<Marker>()
        .toList();
  }

  LatLng _centerFor(List<Marker> markers) {
    if (markers.isEmpty) return const LatLng(0, 0);
    final latitude =
        markers.map((marker) => marker.point.latitude).reduce((a, b) => a + b) /
        markers.length;
    final longitude =
        markers
            .map((marker) => marker.point.longitude)
            .reduce((a, b) => a + b) /
        markers.length;
    return LatLng(latitude, longitude);
  }
}

class _MapMessage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _MapMessage({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
