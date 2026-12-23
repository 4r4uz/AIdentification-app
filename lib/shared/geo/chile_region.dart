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

  bool contains(LatLng point) =>
      point.latitude >= minLatitude &&
      point.latitude <= maxLatitude &&
      point.longitude >= minLongitude &&
      point.longitude <= maxLongitude;

  static RegionBounds fromPoints(Iterable<LatLng> points) {
    final iterator = points.iterator;
    if (!iterator.moveNext()) {
      throw ArgumentError.value(points, 'points', 'Must not be empty.');
    }
    var minLat = iterator.current.latitude;
    var maxLat = minLat;
    var minLng = iterator.current.longitude;
    var maxLng = minLng;
    while (iterator.moveNext()) {
      final p = iterator.current;
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    return RegionBounds(
      minLatitude: minLat,
      maxLatitude: maxLat,
      minLongitude: minLng,
      maxLongitude: maxLng,
    );
  }

  static RegionBounds merge(Iterable<RegionBounds> bounds) {
    final values = bounds.toList();
    if (values.isEmpty) {
      throw ArgumentError.value(bounds, 'bounds', 'Must not be empty.');
    }
    return RegionBounds(
      minLatitude: values
          .map((b) => b.minLatitude)
          .reduce((a, b) => a < b ? a : b),
      maxLatitude: values
          .map((b) => b.maxLatitude)
          .reduce((a, b) => a > b ? a : b),
      minLongitude: values
          .map((b) => b.minLongitude)
          .reduce((a, b) => a < b ? a : b),
      maxLongitude: values
          .map((b) => b.maxLongitude)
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
  static Future<List<ChileRegion>>? _loadFuture;

  final String name;
  final List<ChileRegionPolygon> polygons;
  late final LatLng center = _centerOfLargestPolygon();
  late final List<RegionBounds> searchBounds = _buildSearchBounds();
  late final List<ChileRegionPolygon> displayPolygons = _buildDisplayPolygons();

  // Exact bounds of every outer ring, including small and remote islands.
  late final List<RegionBounds?> _polygonBounds = polygons
      .map((polygon) {
        if (polygon.isEmpty || polygon.first.length < 3) return null;
        return RegionBounds.fromPoints(polygon.first);
      })
      .toList(growable: false);

  static Future<List<ChileRegion>> loadAll() {
    return _loadFuture ??= _loadAll().catchError((
      Object error,
      StackTrace stack,
    ) {
      _loadFuture = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  static Future<List<ChileRegion>> _loadAll() async {
    final raw = await rootBundle.loadString('assets/geo/chile_regions.json');
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['regions'] is! List) {
      throw const FormatException('Invalid Chile regions asset.');
    }
    return (decoded['regions'] as List)
        .map((region) {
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
          return ChileRegion(
            name: region['name'] as String,
            polygons: polygons,
          );
        })
        .toList(growable: false);
  }

  bool contains(LatLng point) {
    for (var i = 0; i < polygons.length; i++) {
      final bounds = _polygonBounds[i];
      if (bounds == null || !bounds.contains(point)) continue;
      final polygon = polygons[i];
      if (!_containsInRing(point, polygon.first)) continue;
      if (!polygon.skip(1).any((hole) => _containsInRing(point, hole))) {
        return true;
      }
    }
    return false;
  }

  LatLng _centerOfLargestPolygon() {
    ChileRegionPolygon? largest;
    var largestArea = -1.0;
    for (final polygon in polygons) {
      if (polygon.isEmpty || polygon.first.isEmpty) continue;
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
    var crossSum = 0.0, latitudeSum = 0.0, longitudeSum = 0.0;
    for (var i = 0; i < ring.length; i++) {
      final a = ring[i], b = ring[(i + 1) % ring.length];
      final cross = a.longitude * b.latitude - b.longitude * a.latitude;
      crossSum += cross;
      latitudeSum += (a.latitude + b.latitude) * cross;
      longitudeSum += (a.longitude + b.longitude) * cross;
    }
    if (crossSum.abs() < 1e-12) return RegionBounds.fromPoints(ring).center;
    return LatLng(latitudeSum / (3 * crossSum), longitudeSum / (3 * crossSum));
  }

  List<RegionBounds> _buildSearchBounds() {
    final components = <({double area, RegionBounds bounds})>[];
    for (var i = 0; i < polygons.length; i++) {
      final bounds = _polygonBounds[i];
      if (bounds == null) continue;
      components.add((
        area: _ringArea(polygons[i].first).abs(),
        bounds: bounds,
      ));
    }
    if (components.isEmpty) {
      throw FormatException('Region "$name" has no searchable geometry.');
    }
    final main = components.reduce((a, b) => a.area >= b.area ? a : b);
    final center = main.bounds.center;
    final nearby = <RegionBounds>[], remote = <RegionBounds>[];
    for (final component in components) {
      if (component == main) {
        nearby.add(component.bounds);
        continue;
      }
      if (component.area < _minimumSearchArea) continue;
      final c = component.bounds.center;
      if ((c.latitude - center.latitude).abs() <= 8 &&
          (c.longitude - center.longitude).abs() <= 10) {
        nearby.add(component.bounds);
      } else {
        remote.add(component.bounds);
      }
    }
    return [RegionBounds.merge(nearby), ...remote];
  }

  List<ChileRegionPolygon> _buildDisplayPolygons() {
    final visible = polygons
        .where(
          (p) =>
              p.isNotEmpty && _ringArea(p.first).abs() >= _minimumDisplayArea,
        )
        .toList();
    if (visible.isNotEmpty) return visible;
    return polygons.isEmpty ? const [] : [polygons.first];
  }

  static bool _containsInRing(LatLng point, List<LatLng> ring) {
    if (ring.length < 3) return false;
    var inside = false;
    for (
      var i = 0, previous = ring.length - 1;
      i < ring.length;
      previous = i++
    ) {
      final a = ring[previous], b = ring[i];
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
      if ((a.latitude > point.latitude) != (b.latitude > point.latitude)) {
        final crossing =
            (b.longitude - a.longitude) *
                (point.latitude - a.latitude) /
                (b.latitude - a.latitude) +
            a.longitude;
        if (point.longitude < crossing) inside = !inside;
      }
    }
    return inside;
  }

  static double _ringArea(List<LatLng> ring) {
    var area = 0.0;
    for (var i = 0; i < ring.length; i++) {
      final a = ring[i], b = ring[(i + 1) % ring.length];
      area += a.longitude * b.latitude - b.longitude * a.latitude;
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
