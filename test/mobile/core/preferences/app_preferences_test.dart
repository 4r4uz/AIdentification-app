import 'package:aidentification_app/mobile/core/preferences/app_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('photo auto-save is disabled by default', () async {
    expect(await AppPreferences.shouldAutoSaveIdentificationPhotos(), isFalse);
  });

  test('photo auto-save preference is persisted', () async {
    await AppPreferences.setAutoSaveIdentificationPhotos(true);

    expect(await AppPreferences.shouldAutoSaveIdentificationPhotos(), isTrue);
  });
}
