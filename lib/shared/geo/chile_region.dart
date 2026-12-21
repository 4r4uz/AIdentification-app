import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

typedef ChileRegionPolygon = List<List<LatLng>>;

class RegionBounds {
  const RegionBounds({
    required this.minLatitude,
    required this.maxLatitude,
    required this.minLongitude,
    required this.maxLongitude,
  });

  final double minLatitude;
  final double maxLatitude;
  final double minLongitude;
  final double maxLongitude;

  LatLng get center => LatLng(
    (minLatitude + maxLatitude) / 2,
    (minLongitude + maxLongitude) / 2,
  );

  static RegionBounds fromPoints(Iterable<LatLng> points) {
    final coordinates = points.toList();
    if (coordinates.isEmpty) {
      throw ArgumentError.value(points, 'points', 'Must not be empty.');
    }

    return RegionBounds(
      minLatitude: coordinates
          .map((point) => point.latitude)
          .reduce((a, b) => a < b ? a : b),
      maxLatitude: coordinates
          .map((point) => point.latitude)
          .reduce((a, b) => a > b ? a : b),
      minLongitude: coordinates
          .map((point) => point.longitude)
          .reduce((a, b) => a < b ? a : b),
      maxLongitude: coordinates
          .map((point) => point.longitude)
          .reduce((a, b) => a > b ? a : b),
    );
  }

  static RegionBounds merge(Iterable<RegionBounds> bounds) {
    final values = bounds.toList();
    if (values.isEmpty) {
      throw ArgumentError.value(bounds, 'bounds', 'Must not be empty.');
    }

    return RegionBounds(
      minLatitude: values
          .map((bound) => bound.minLatitude)
          .reduce((a, b) => a < b ? a : b),
      maxLatitude: values
          .map((bound) => bound.maxLatitude)
          .reduce((a, b) => a > b ? a : b),
      minLongitude: values
          .map((bound) => bound.minLongitude)
          .reduce((a, b) => a < b ? a : b),
      maxLongitude: values
          .map((bound) => bound.maxLongitude)
          .reduce((a, b) => a > b ? a : b),
    );
  }
}

/// Region boundaries shared by the mobile map and the administrative panel.
class ChileRegion {
  ChileRegion({required this.name, required this.polygons});

  static const chileBounds = RegionBounds(
    minLatitude: -56.0,
    maxLatitude: -17.0,
    minLongitude: -110.0,
    maxLongitude: -66.0,
  );

  static const _minimumSearchArea = 0.001;
  static const _minimumDisplayArea = 0.0005;

  final String name;
  final List<ChileRegionPolygon> polygons;

  late final LatLng center = _centerOfLargestPolygon();
  late final List<RegionBounds> searchBounds = _buildSearchBounds();
  late final List<ChileRegionPolygon> displayPolygons = _buildDisplayPolygons();

  static Future<List<ChileRegion>> loadAll() async {
    final raw = await rootBundle.loadString('assets/geo/chile_regions.json');
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['regions'] is! List) {
      throw const FormatException('Invalid Chile regions asset.');
    }

    return (decoded['regions'] as List).map((region) {
      if (region is! Map<String, dynamic> ||
          region['name'] is! String ||
          region['polygons'] is! List) {
        throw const FormatException('Invalid Chile region entry.');
      }

      final polygons = (region['polygons'] as List).map((polygon) {
        if (polygon is! List) {
          throw const FormatException('Invalid region polygon.');
        }
        return polygon.map((ring) {
          if (ring is! List) {
            throw const FormatException('Invalid polygon ring.');
          }
          return ring.map((coordinate) {
            if (coordinate is! List ||
                coordinate.length < 2 ||
                coordinate[0] is! num ||
                coordinate[1] is! num) {
              throw const FormatException('Invalid polygon coordinate.');
            }
            return LatLng(
              (coordinate[1] as num).toDouble(),
              (coordinate[0] as num).toDouble(),
            );
          }).toList();
        }).toList();
      }).toList();

      return ChileRegion(name: region['name'] as String, polygons: polygons);
    }).toList();
  }

  bool contains(LatLng point) {
    for (final polygon in polygons) {
      if (polygon.isEmpty || !_containsInRing(point, polygon.first)) continue;
      final isInHole = polygon
          .skip(1)
          .any((hole) => _containsInRing(point, hole));
      if (!isInHole) return true;
    }
    return false;
  }

  LatLng _centerOfLargestPolygon() {
    ChileRegionPolygon? largest;
    var largestArea = -1.0;
    for (final polygon in polygons) {
      if (polygon.isEmpty) continue;
      final area = _ringArea(polygon.first).abs();
      if (area > largestArea) {
        largest = polygon;
        largestArea = area;
      }
    }
    if (largest == null) {
      throw FormatException('Region "$name" has no polygon geometry.');
    }

    final ring = largest.first;
    var crossSum = 0.0;
    var latitudeSum = 0.0;
    var longitudeSum = 0.0;
    for (var index = 0; index < ring.length; index++) {
      final current = ring[index];
      final next = ring[(index + 1) % ring.length];
      final cross =
          current.longitude * next.latitude - next.longitude * current.latitude;
      crossSum += cross;
      latitudeSum += (current.latitude + next.latitude) * cross;
      longitudeSum += (current.longitude + next.longitude) * cross;
    }
    if (crossSum.abs() < 1e-12) {
      return RegionBounds.fromPoints(ring).center;
    }
    return LatLng(latitudeSum / (3 * crossSum), longitudeSum / (3 * crossSum));
  }

  List<RegionBounds> _buildSearchBounds() {
    final components = <({double area, RegionBounds bounds})>[];
    for (final polygon in polygons) {
      if (polygon.isEmpty || polygon.first.length < 3) continue;
      components.add((
        area: _ringArea(polygon.first).abs(),
        bounds: RegionBounds.fromPoints(polygon.first),
      ));
    }
    if (components.isEmpty) {
      throw FormatException('Region "$name" has no searchable geometry.');
    }

    final main = components.reduce((a, b) => a.area >= b.area ? a : b);
    final mainCenter = main.bounds.center;
    final nearby = components.where((component) {
      final center = component.bounds.center;
      return component == main ||
          (component.area >= _minimumSearchArea &&
              (center.latitude - mainCenter.latitude).abs() <= 8 &&
              (center.longitude - mainCenter.longitude).abs() <= 10);
    }).toList();
    final remote = components.where((component) {
      final center = component.bounds.center;
      return component.area >= _minimumSearchArea &&
              (center.latitude - mainCenter.latitude).abs() > 8 ||
          (component.area >= _minimumSearchArea &&
              (center.longitude - mainCenter.longitude).abs() > 10);
    });

    return [
      RegionBounds.merge(nearby.map((component) => component.bounds)),
      ...remote.map((component) => component.bounds),
    ];
  }

  List<ChileRegionPolygon> _buildDisplayPolygons() {
    final visible = polygons
        .where(
          (polygon) =>
              polygon.isNotEmpty &&
              _ringArea(polygon.first).abs() >= _minimumDisplayArea,
        )
        .toList();
    if (visible.isNotEmpty) return visible;
    return polygons.isEmpty ? const [] : [polygons.first];
  }

  static bool _containsInRing(LatLng point, List<LatLng> ring) {
    if (ring.length < 3) return false;

    var inside = false;
    for (
      var index = 0, previous = ring.length - 1;
      index < ring.length;
      previous = index++
    ) {
      final a = ring[previous];
      final b = ring[index];
      final cross =
          (point.longitude - a.longitude) * (b.latitude - a.latitude) -
          (point.latitude - a.latitude) * (b.longitude - a.longitude);
      if (cross.abs() < 1e-9 &&
          point.longitude >=
              (a.longitude < b.longitude ? a.longitude : b.longitude) &&
          point.longitude <=
              (a.longitude > b.longitude ? a.longitude : b.longitude) &&
          point.latitude >=
              (a.latitude < b.latitude ? a.latitude : b.latitude) &&
          point.latitude <=
              (a.latitude > b.latitude ? a.latitude : b.latitude)) {
        return true;
      }

      final crossesLatitude =
          (a.latitude > point.latitude) != (b.latitude > point.latitude);
      if (crossesLatitude) {
        final crossingLongitude =
            (b.longitude - a.longitude) *
                (point.latitude - a.latitude) /
                (b.latitude - a.latitude) +
            a.longitude;
        if (point.longitude < crossingLongitude) inside = !inside;
      }
    }
    return inside;
  }

  static double _ringArea(List<LatLng> ring) {
    var area = 0.0;
    for (var index = 0; index < ring.length; index++) {
      final current = ring[index];
      final next = ring[(index + 1) % ring.length];
      area +=
          current.longitude * next.latitude - next.longitude * current.latitude;
    }
    return area / 2;
  }
}

ChileRegion? findChileRegionContaining(
  LatLng point,
  Iterable<ChileRegion> regions,
) {
  for (final region in regions) {
    if (region.contains(point)) return region;
  }
  return null;
}
