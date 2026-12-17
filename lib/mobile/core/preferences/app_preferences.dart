import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  static const _autoSavePhotosKey = 'auto_save_identification_photos';

  static Future<bool> shouldAutoSaveIdentificationPhotos() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_autoSavePhotosKey) ?? false;
  }

  static Future<void> setAutoSaveIdentificationPhotos(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(_autoSavePhotosKey, enabled);
    if (!saved) {
      throw StateError('No se pudo guardar la preferencia de fotos.');
    }
  }
}
