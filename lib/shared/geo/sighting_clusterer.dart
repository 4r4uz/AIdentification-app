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

    final latitudeCellSize = cellSizeKm / _earthKmPerLatitudeDegree;
    final cells =
        <
          ({int latitude, int longitude}),
          Map<int?, List<SightingMapRecord>>
        >{};

    for (final sighting in sightings) {
      final latitude = sighting.location.latitude;
      final longitude = sighting.location.longitude;
      if (!latitude.isFinite ||
          !longitude.isFinite ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        continue;
      }

      final latitudeCell = ((latitude + 90) / latitudeCellSize).floor();
      final cellCenterLatitude =
          -90 + (latitudeCell + 0.5) * latitudeCellSize;
      final longitudeScale = math.cos(cellCenterLatitude * math.pi / 180);
      if (longitudeScale <= 0) continue;

      final longitudeCellSize = latitudeCellSize / longitudeScale;
      final longitudeCell =
          ((longitude + 180) / longitudeCellSize).floor();
      final cell = (latitude: latitudeCell, longitude: longitudeCell);
      cells
          .putIfAbsent(cell, () => <int?, List<SightingMapRecord>>{})
          .putIfAbsent(sighting.speciesId, () => <SightingMapRecord>[])
          .add(sighting);
    }

    final clusters = <SightingMapCluster>[];
    final cellEntries = cells.entries.toList()
      ..sort((a, b) {
        final latitudeOrder = a.key.latitude.compareTo(b.key.latitude);
        return latitudeOrder != 0
            ? latitudeOrder
            : a.key.longitude.compareTo(b.key.longitude);
      });
    for (final entry in cellEntries) {
      final speciesGroups = entry.value.entries.toList()
        ..sort((a, b) => (a.key ?? -1).compareTo(b.key ?? -1));
      final latitude = -90 + (entry.key.latitude + 0.5) * latitudeCellSize;
      final longitudeScale = math.cos(latitude * math.pi / 180);
      final longitudeCellSize = latitudeCellSize / longitudeScale;
      final longitude = -180 + (entry.key.longitude + 0.5) * longitudeCellSize;

      final groups = speciesGroups.map((group) {
        final representative = group.value.firstWhere(
          (sighting) => sighting.imageUrl?.trim().isNotEmpty ?? false,
          orElse: () => group.value.firstWhere(
            (sighting) => sighting.speciesName?.trim().isNotEmpty ?? false,
            orElse: () => group.value.first,
          ),
        );
        return SightingSpeciesGroup(
          speciesId: group.key,
          speciesName: representative.speciesName,
          imageUrl: representative.imageUrl,
          count: group.value.length,
        );
      }).toList()
        ..sort((a, b) {
          final countOrder = b.count.compareTo(a.count);
          return countOrder != 0
              ? countOrder
              : (a.speciesId ?? -1).compareTo(b.speciesId ?? -1);
        });

      clusters.add(
        SightingMapCluster(
          location: LatLng(latitude, longitude),
          count: groups.fold(0, (total, group) => total + group.count),
          cellSizeKm: cellSizeKm,
          speciesGroups: groups,
        ),
      );
    }

    return clusters;
  }
}
