import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

enum SightingMapDisplayMode { grouped, individual }

class SightingMapRecord {
  const SightingMapRecord({
    required this.id,
    required this.location,
    this.speciesId,
    this.speciesName,
    this.imageUrl,
    this.recordedAt,
  });
  final String id;
  final LatLng location;
  final int? speciesId;
  final String? speciesName;
  final String? imageUrl;
  final DateTime? recordedAt;
}

class SightingMapCluster {
  const SightingMapCluster({
    required this.location,
    required this.count,
    required this.cellSizeKm,
    required this.speciesGroups,
  });
  final LatLng location;
  final int count;
  final double cellSizeKm;
  final List<SightingSpeciesGroup> speciesGroups;
  SightingSpeciesGroup get representativeSpecies => speciesGroups.first;
  String? get speciesName => representativeSpecies.speciesName;
  String? get imageUrl => representativeSpecies.imageUrl;
}

class SightingSpeciesGroup {
  const SightingSpeciesGroup({
    required this.speciesId,
    required this.speciesName,
    required this.imageUrl,
    required this.count,
  });
  final int? speciesId;
  final String? speciesName;
  final String? imageUrl;
  final int count;
}

class _SpeciesAccumulator {
  _SpeciesAccumulator(this.representative);
  SightingMapRecord representative;
  int count = 0;
  int _quality(SightingMapRecord s) => (s.imageUrl?.trim().isNotEmpty ?? false)
      ? 2
      : (s.speciesName?.trim().isNotEmpty ?? false)
      ? 1
      : 0;
  void add(SightingMapRecord s) {
    count++;
    if (_quality(s) > _quality(representative)) representative = s;
  }
}

class _CellAccumulator {
  int count = 0;
  final groups = <int?, _SpeciesAccumulator>{};
  void add(SightingMapRecord s) {
    count++;
    groups.putIfAbsent(s.speciesId, () => _SpeciesAccumulator(s)).add(s);
  }
}

class SightingClusterer {
  static const minimumCellSizeKm = 10.0;
  static const _earthKmPerLatitudeDegree = 111.32;

  static double cellSizeForZoom(double zoom) {
    if (zoom < 5) return 250;
    if (zoom < 6.5) return 100;
    if (zoom < 8) return 50;
    if (zoom < 10) return 20;
    return minimumCellSizeKm;
  }

  static List<SightingMapCluster> cluster(
    Iterable<SightingMapRecord> sightings, {
    double cellSizeKm = minimumCellSizeKm,
  }) {
    if (!cellSizeKm.isFinite || cellSizeKm <= 0) {
      throw ArgumentError.value(
        cellSizeKm,
        'cellSizeKm',
        'Must be a finite positive number.',
      );
    }
    final latSize = cellSizeKm / _earthKmPerLatitudeDegree;
    final cells = <({int latitude, int longitude}), _CellAccumulator>{};
    // Longitude scale is constant within each latitude row.
    final rowSizes = <int, double>{};
    for (final s in sightings) {
      final lat = s.location.latitude, lng = s.location.longitude;
      if (!lat.isFinite ||
          !lng.isFinite ||
          lat < -90 ||
          lat > 90 ||
          lng < -180 ||
          lng > 180) {
        continue;
      }
      final row = ((lat + 90) / latSize).floor();
      final centerLat = -90 + (row + 0.5) * latSize;
      final lngSize = rowSizes.putIfAbsent(row, () {
        final scale = math.cos(centerLat * math.pi / 180);
        return scale > 0 ? latSize / scale : 0;
      });
      if (lngSize <= 0) continue;
      final column = ((lng + 180) / lngSize).floor();
      cells
          .putIfAbsent((
            latitude: row,
            longitude: column,
          ), () => _CellAccumulator())
          .add(s);
    }
    final entries = cells.entries.toList()
      ..sort((a, b) {
        final order = a.key.latitude.compareTo(b.key.latitude);
        return order != 0 ? order : a.key.longitude.compareTo(b.key.longitude);
      });
    return entries.map((entry) {
      final lat = -90 + (entry.key.latitude + 0.5) * latSize;
      final lng =
          -180 + (entry.key.longitude + 0.5) * rowSizes[entry.key.latitude]!;
      final groups =
          entry.value.groups.entries
              .map(
                (g) => SightingSpeciesGroup(
                  speciesId: g.key,
                  speciesName: g.value.representative.speciesName,
                  imageUrl: g.value.representative.imageUrl,
                  count: g.value.count,
                ),
              )
              .toList()
            ..sort((a, b) {
              final order = b.count.compareTo(a.count);
              return order != 0
                  ? order
                  : (a.speciesId ?? -1).compareTo(b.speciesId ?? -1);
            });
      return SightingMapCluster(
        location: LatLng(lat, lng),
        count: entry.value.count,
        cellSizeKm: cellSizeKm,
        speciesGroups: groups,
      );
    }).toList();
  }
}
