import 'package:aidentification_app/shared/geo/chile_region.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChileRegion', () {
    test('checks points against polygon exteriors and holes', () {
      final region = ChileRegion(
        name: 'Test region',
        polygons: [
          [
            [
              LatLng(0, 0),
              LatLng(0, 4),
              LatLng(4, 4),
              LatLng(4, 0),
              LatLng(0, 0),
            ],
            [
              LatLng(1, 1),
              LatLng(1, 3),
              LatLng(3, 3),
              LatLng(3, 1),
              LatLng(1, 1),
            ],
          ],
        ],
      );

      expect(region.contains(const LatLng(0.5, 0.5)), isTrue);
      expect(region.contains(const LatLng(2, 2)), isFalse);
      expect(region.contains(const LatLng(5, 5)), isFalse);
      expect(
        findChileRegionContaining(const LatLng(0.5, 0.5), [region]),
        same(region),
      );
      expect(findChileRegionContaining(const LatLng(2, 2), [region]), isNull);
    });

    test('loads the Chile boundary asset and identifies Santiago', () async {
      final regions = await ChileRegion.loadAll();
      final santiago = regions.singleWhere(
        (region) => region.name == 'Región Metropolitana de Santiago',
      );

      expect(regions, hasLength(16));
      expect(santiago.contains(const LatLng(-33.45, -70.66)), isTrue);
      expect(santiago.searchBounds, isNotEmpty);
    });

    test('keeps remote islands in a separate regional search area', () async {
      final regions = await ChileRegion.loadAll();
      final valparaiso = regions.singleWhere(
        (region) => region.name == 'Región de Valparaíso',
      );

      expect(valparaiso.searchBounds.length, greaterThan(1));
      expect(valparaiso.contains(const LatLng(-27.12, -109.37)), isTrue);
    });
  });
}
