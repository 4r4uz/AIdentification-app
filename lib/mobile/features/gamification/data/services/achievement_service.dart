import '/mobile/features/gamification/data/models/achievement_model.dart';
import '/supabase/supabase_service.dart';

class AchievementService {
  final SupabaseService _supabaseService = SupabaseService();

  /// Entrega en Supabase los logros cumplidos y devuelve el catálogo.
  /// Sin sesión iniciada devuelve null.
  Future<List<AchievementModel>?> getMyAchievements() async {
    if (_supabaseService.currentUser == null) return null;

    final response = await _supabaseService.client.rpc('get_my_achievements');
    if (response is! List) {
      throw const FormatException('La respuesta de los logros es inválida.');
    }
    return [
      for (final row in response)
        AchievementModel.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
  }
}
