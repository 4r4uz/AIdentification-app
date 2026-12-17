import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:aidentification_app/shared/geo/sighting_clusterer.dart';

void main() {
  group('SightingClusterer', () {
    test('groups same-species sightings into approximate cells', () {
      final sightings = [
        SightingMapRecord(
          id: '1',
          location: const LatLng(-36, -72),
          speciesId: 7,
          speciesName: 'Pudú',
          imageUrl: 'https://example.test/pudu.jpg',
        ),
        SightingMapRecord(
          id: '2',
          location: const LatLng(-36.001, -72.001),
          speciesId: 7,
          speciesName: 'Pudú',
          imageUrl: 'https://example.test/pudu.jpg',
        ),
      ];

      final clusters = SightingClusterer.cluster(sightings);

      expect(clusters, hasLength(1));
      expect(clusters.single.count, 2);
      expect(clusters.single.speciesName, 'Pudú');
      expect(clusters.single.location, isNot(sightings.first.location));
    });

    test('shows one area bubble with its species represented', () {
      final clusters = SightingClusterer.cluster([
        SightingMapRecord(
          id: 'pudu-1',
          location: const LatLng(-36, -72),
          speciesId: 7,
          speciesName: 'Pudú',
        ),
        SightingMapRecord(
          id: 'pudu-2',
          location: const LatLng(-36.001, -72.001),
          speciesId: 7,
          speciesName: 'Pudú',
        ),
        SightingMapRecord(
          id: 'fox',
          location: const LatLng(-36, -72),
          speciesId: 8,
          speciesName: 'Zorro',
        ),
      ]);

      expect(clusters, hasLength(1));
      expect(clusters.single.count, 3);
      expect(clusters.single.speciesGroups, hasLength(2));
      expect(clusters.single.speciesName, 'Pudú');
    });

    test('keeps distant sightings in separate groups', () {
      final clusters = SightingClusterer.cluster([
        SightingMapRecord(
          id: 'north',
          location: const LatLng(-36, -72),
          speciesId: 7,
        ),
        SightingMapRecord(
          id: 'south',
          location: const LatLng(-35.9, -72),
          speciesId: 7,
        ),
      ]);

      expect(clusters, hasLength(2));
      expect(clusters.every((cluster) => cluster.count == 1), isTrue);
    });

    test('uses broader cells at low map zoom', () {
      expect(SightingClusterer.cellSizeForZoom(4.2), 250);
      expect(SightingClusterer.cellSizeForZoom(8), 20);
      expect(SightingClusterer.cellSizeForZoom(13), 10);
    });
  });
}
