import 'package:aidentification_app/web/presentation/widgets/detection_thumbnail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final requests = <String>[];
  final originalLoader = DetectionThumbnail.signedUrlLoader;

  setUp(() {
    requests.clear();
    DetectionThumbnail.clearSignedUrlCache();
    DetectionThumbnail.signedUrlLoader = (bucket, path, _) async {
      requests.add('$bucket/$path');
      return 'https://example.com/signed/$path';
    };
  });

  tearDown(() => DetectionThumbnail.signedUrlLoader = originalLoader);

  Future<void> show(WidgetTester tester, String? path, {Key? key}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DetectionThumbnail(key: key, imagePath: path, size: 40),
      ),
    );
    await tester.pump();
  }

  String shownUrl(WidgetTester tester) =>
      (tester.widget<Image>(find.byType(Image)).image as NetworkImage).url;

  testWidgets('signs detection photos and reuses the link', (tester) async {
    await show(tester, 'u/a.jpg', key: const ValueKey(1));
    expect(shownUrl(tester), 'https://example.com/signed/u/a.jpg');
    await show(tester, 'u/a.jpg', key: const ValueKey(2));
    expect(requests, ['detection-images/u/a.jpg']);
  });

  testWidgets('updates the photo when the row is reused', (tester) async {
    await show(tester, 'u/a.jpg');
    await show(tester, 'u/b.jpg');
    expect(shownUrl(tester), 'https://example.com/signed/u/b.jpg');
  });

  testWidgets('uses full URLs without signing them', (tester) async {
    await show(tester, 'https://example.com/species.jpg');
    expect(shownUrl(tester), 'https://example.com/species.jpg');
    expect(requests, isEmpty);
  });

  testWidgets('shows the placeholder on failure and retries later', (
    tester,
  ) async {
    var attempts = 0;
    DetectionThumbnail.signedUrlLoader = (_, _, _) async {
      attempts++;
      throw Exception('Object not found');
    };
    await show(tester, 'u/a.jpg', key: const ValueKey(1));
    expect(find.byIcon(Icons.pets_outlined), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    await show(tester, 'u/a.jpg', key: const ValueKey(2));
    expect(attempts, 2);
  });
}
