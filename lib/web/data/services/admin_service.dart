import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../supabase/supabase_service.dart';
import '../models/billing_admin_page.dart';
import '../../../shared/geo/chile_region.dart';

/// Supabase no informa un error cuando las políticas de acceso impiden editar
/// o eliminar un logro: responde sin filas modificadas.
class AchievementNotChangedException implements Exception {
  const AchievementNotChangedException();

  @override
  String toString() => 'Supabase no modificó ningún logro.';
}

/// Modelo tipado para las estadísticas del dashboard administrativo.
class DashboardStats {
  final int totalDetections;
  final int totalSpecies;
  final int totalUsers;
  final double averageConfidence;

  const DashboardStats({
    required this.totalDetections,
    required this.totalSpecies,
    required this.totalUsers,
    required this.averageConfidence,
  });

  factory DashboardStats.empty() => const DashboardStats(
    totalDetections: 0,
    totalSpecies: 0,
    totalUsers: 0,
    averageConfidence: 0.0,
  );
}

class AdminPageResult {
  final int count;
  final List<Map<String, dynamic>> items;

  const AdminPageResult({required this.count, required this.items});

  const AdminPageResult.empty() : count = 0, items = const [];
}

/// Capa de servicio para el panel de administración web.
/// Alineada 100% con el esquema SQL de AnimalPedia.
class AdminService {
  final SupabaseClient _client = SupabaseService().client;

  // TODO: Add provider-specific checkout and portal methods after selection.
  Future<BillingAdminPage> getBillingAdminPage({
    required String section,
    required int page,
    required String status,
    required String search,
  }) async {
    final response = await _client.functions.invoke(
      'admin-billing',
      body: {
        'section': section,
        'page': page,
        'page_size': 25,
        'status': status,
        'search': search,
      },
    );

    if (response.status >= 400) {
      final data = response.data;
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ?? 'No se pudo cargar la información de pagos.');
    }

    final data = response.data;
    if (data is! Map) {
      throw Exception(
        'La respuesta de facturación no tiene un formato válido.',
      );
    }
    return BillingAdminPage.fromJson(Map<String, dynamic>.from(data));
  }

  // ---------------------------------------------------------------------
  // 1. Estadísticas del dashboard
  // ---------------------------------------------------------------------
  Future<DashboardStats> getDashboardStats() async {
    try {
      final detectionsRes = await _client
          .from('detections')
          .select('id')
          .count(CountOption.exact);

      final speciesRes = await _client
          .from('species')
          .select('id')
          .count(CountOption.exact);

      final usersRes = await _client
          .from('profiles')
          .select('id')
          .count(CountOption.exact);

      final List<dynamic> confidenceRows = await _client
          .from('detections')
          .select('confidence')
          .limit(100);

      final averageConfidence = _calculateAverageConfidence(confidenceRows);

      return DashboardStats(
        totalDetections: detectionsRes.count,
        totalSpecies: speciesRes.count,
        totalUsers: usersRes.count,
        averageConfidence: averageConfidence,
      );
    } catch (e, stack) {
      debugPrint('[AdminService] Error en getDashboardStats: $e');
      debugPrint('[AdminService] StackTrace: $stack');
      return DashboardStats.empty(); // Retorna vacío en vez de romper la app
    }
  }

  double _calculateAverageConfidence(List<dynamic> rows) {
    if (rows.isEmpty) return 0.0;

    final values = rows
        .map((row) => (row as Map<String, dynamic>)['confidence'])
        .whereType<num>()
        .map((value) => value.toDouble())
        .toList();

    if (values.isEmpty) return 0.0;

    final sum = values.reduce((a, b) => a + b);
    return sum / values.length;
  }

  // ---------------------------------------------------------------------
  // Coordenadas de detecciones recientes para el mapa
  // ---------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getRecentMapDetections({
    int limit = 100,
    required List<ChileRegion> regions,
    ChileRegion? region,
    LatLng? nearby,
  }) async {
    final bounds = region?.searchBounds.toList() ?? [ChileRegion.chileBounds];
    if (nearby != null) {
      bounds.add(
        RegionBounds(
          minLatitude: nearby.latitude - 0.25,
          maxLatitude: nearby.latitude + 0.25,
          minLongitude: nearby.longitude - 0.25,
          maxLongitude: nearby.longitude + 0.25,
        ),
      );
    }

    final requests = await Future.wait(
      bounds.map((area) {
        return _client
            .from('detections')
            .select('id, species_id, location_lat, location_lng, created_at')
            .gte('location_lat', area.minLatitude)
            .lte('location_lat', area.maxLatitude)
            .gte('location_lng', area.minLongitude)
            .lte('location_lng', area.maxLongitude)
            .order('created_at', ascending: false)
            .limit(limit * 10);
      }),
    );

    final detectionsById = <String, Map<String, dynamic>>{};
    for (final response in requests) {
      for (final row in response) {
        final detection = Map<String, dynamic>.from(row);
        final latitude = (detection['location_lat'] as num?)?.toDouble();
        final longitude = (detection['location_lng'] as num?)?.toDouble();
        if (latitude == null || longitude == null) continue;

        final point = LatLng(latitude, longitude);
        final isInSelectedArea = region != null
            ? region.contains(point)
            : regions.any((item) => item.contains(point));
        if (!isInSelectedArea) continue;

        final id = detection['id']?.toString();
        if (id != null) detectionsById[id] = detection;
      }
    }

    final detections = detectionsById.values.toList()
      ..sort((a, b) {
        final aCreated = a['created_at']?.toString() ?? '';
        final bCreated = b['created_at']?.toString() ?? '';
        return bCreated.compareTo(aCreated);
      });
    final recent = detections.take(limit).toList();
    final speciesIds = recent
        .map((detection) => detection['species_id'])
        .whereType<num>()
        .map((id) => id.toInt())
        .toSet()
        .toList();
    final speciesById = <int, Map<String, dynamic>>{};
    if (speciesIds.isNotEmpty) {
      final speciesResponse = await _client
          .from('species')
          .select('id, name_common, image_url')
          .inFilter('id', speciesIds);
      for (final row in speciesResponse) {
        final species = Map<String, dynamic>.from(row);
        final id = (species['id'] as num?)?.toInt();
        if (id != null) speciesById[id] = species;
      }
    }

    for (final detection in recent) {
      final speciesId = (detection['species_id'] as num?)?.toInt();
      final species = speciesId == null ? null : speciesById[speciesId];
      detection['species_name'] = species?['name_common'];
      detection['image_url'] = species?['image_url'];
    }
    return recent;
  }

  // ---------------------------------------------------------------------
  // 2. Detecciones recientes (Cruce blindado con species + profiles)
  // ---------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getRecentDetections({
    int limit = 100,
  }) async {
    try {
      final response = await _client
          .from('detections')
          .select('''
            id,
            user_id,
            species_id,
            image_path,
            confidence,
            location_lat,
            location_lng,
            created_at
          ''')
          .order('created_at', ascending: false)
          .limit(limit);

      final detections = List<Map<String, dynamic>>.from(response);

      return await _attachDetectionRelations(detections);
    } catch (e, stack) {
      debugPrint('[AdminService] Error en getRecentDetections: $e');
      debugPrint('[AdminService] StackTrace: $stack');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAllDetections() async {
    const pageSize = 500;
    final detections = <Map<String, dynamic>>[];

    for (var offset = 0; ; offset += pageSize) {
      final response = await _client
          .from('detections')
          .select('''
            id,
            user_id,
            species_id,
            image_path,
            confidence,
            location_lat,
            location_lng,
            created_at
          ''')
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, offset + pageSize - 1);
      final page = List<Map<String, dynamic>>.from(response);
      detections.addAll(await _attachDetectionRelations(page));
      if (page.length < pageSize) break;
    }

    return detections;
  }

  Future<List<Map<String, dynamic>>> _attachDetectionRelations(
    List<Map<String, dynamic>> detections,
  ) async {
    // 1. Extraemos IDs únicos de usuarios y de especies
    final userIds = detections
        .map((d) => d['user_id']?.toString())
        .whereType<String>()
        .toSet()
        .toList();

    final speciesIds = detections
        .map((d) => d['species_id'])
        .whereType<int>()
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> profilesById = {};
    final Map<int, Map<String, dynamic>> speciesById = {};

    // 2. Consultamos los perfiles asociados
    if (userIds.isNotEmpty) {
      try {
        final profilesRes = await _client
            .from('profiles')
            .select('id, username, avatar_url')
            .inFilter('id', userIds);

        for (final p in profilesRes) {
          final map = Map<String, dynamic>.from(p);
          final id = map['id']?.toString();
          if (id != null) profilesById[id] = map;
        }
      } catch (e) {
        debugPrint('[AdminService] Aviso al cruzar profiles: $e');
      }
    }

    // 3. Consultamos las especies asociadas
    if (speciesIds.isNotEmpty) {
      try {
        final speciesRes = await _client
            .from('species')
            .select('id, name_common, name_scientific, habitat, image_url')
            .inFilter('id', speciesIds);

        for (final s in speciesRes) {
          final map = Map<String, dynamic>.from(s);
          final id = map['id'] as int?;
          if (id != null) speciesById[id] = map;
        }
      } catch (e) {
        debugPrint('[AdminService] Aviso al cruzar species: $e');
      }
    }

    // 4. Inyectamos 'profiles' y 'species' en cada detección
    for (final d in detections) {
      final uid = d['user_id']?.toString();
      final sid = d['species_id'] as int?;

      d['profiles'] =
          (uid != null ? profilesById[uid] : null) ??
          {
            'username': uid != null
                ? 'Usuario (${uid.substring(0, uid.length > 6 ? 6 : uid.length)})'
                : 'Anónimo',
            'avatar_url': null,
          };

      d['species'] =
          (sid != null ? speciesById[sid] : null) ??
          {
            'id': sid,
            'name_common': sid != null ? 'Especie #$sid' : 'Sin clasificar',
            'name_scientific': 'Pendiente de validación',
            'image_url': null,
          };
    }

    return detections;
  }

  Future<List<Map<String, dynamic>>> getDetectionActivity(
    DateTime start,
    DateTime end,
  ) async {
    if (start.isAfter(end)) {
      throw ArgumentError.value(start, 'start', 'Debe ser anterior al fin.');
    }

    const pageSize = 500;
    final startUtc = start.toUtc().toIso8601String();
    final endUtc = end.toUtc().toIso8601String();
    final detections = <Map<String, dynamic>>[];

    for (var offset = 0; ; offset += pageSize) {
      final response = await _client
          .from('detections')
          .select('id, created_at')
          .gte('created_at', startUtc)
          .lte('created_at', endUtc)
          .order('created_at', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + pageSize - 1);
      final page = List<Map<String, dynamic>>.from(response);
      detections.addAll(page);
      if (page.length < pageSize) return detections;
    }
  }

  /// Elimina un registro de detección por su ID (integer).
  Future<void> deleteDetection(int detectionId) async {
    try {
      await _client.from('detections').delete().eq('id', detectionId);
    } catch (e) {
      debugPrint(
        '[AdminService] Error al eliminar la detección #$detectionId: $e',
      );
      rethrow;
    }
  }

  /// Moderación (HU-15): Corrige o reasigna la especie de un avistamiento.
  Future<void> updateDetectionSpecies(int detectionId, int newSpeciesId) async {
    try {
      await _client
          .from('detections')
          .update({'species_id': newSpeciesId})
          .eq('id', detectionId);
    } catch (e) {
      debugPrint(
        '[AdminService] Error al reasignar especie en detección #$detectionId: $e',
      );
      rethrow;
    }
  }

  /// Retorna el listado completo de usuarios registrados en el sistema.
  Future<List<Map<String, dynamic>>> getUsersList() async {
    try {
      final response = await _client
          .from('profiles')
          .select('id, username, avatar_url, created_at, role, is_active')
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('[AdminService] Error en getUsersList: $e');
      rethrow;
    }
  }

  /// Crea un usuario de autenticación y su perfil asociado.
  Future<void> createUser({
    required String email,
    required String password,
    required String username,
  }) async {
    final response = await _client.functions.invoke(
      'admin-create-user',
      body: {'email': email, 'password': password, 'username': username},
    );

    if (response.status >= 400) {
      throw Exception(
        response.data?['error']?.toString() ?? 'No se pudo crear el usuario.',
      );
    }
  }

  /// Actualiza la información de un usuario (ej. nombre de usuario)
  Future<void> updateUserProfile(
    String userId,
    Map<String, dynamic> updates,
  ) async {
    try {
      await _client.from('profiles').update(updates).eq('id', userId);
    } catch (e) {
      debugPrint(
        '[AdminService] Error al actualizar perfil de usuario $userId: $e',
      );
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getManagedUser(String userId) async {
    final response = await _client.functions.invoke(
      'admin-get-user',
      body: {'user_id': userId},
    );

    if (response.status >= 400) {
      throw Exception(
        response.data?['error']?.toString() ?? 'No se pudo cargar el usuario.',
      );
    }

    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> updateManagedUser({
    required String userId,
    required String username,
    String? email,
    String? password,
  }) async {
    final response = await _client.functions.invoke(
      'admin-update-user',
      body: {
        'user_id': userId,
        'username': username,
        if (email != null && email.isNotEmpty) 'email': email,
        if (password != null && password.isNotEmpty) 'password': password,
      },
    );

    if (response.status >= 400) {
      throw Exception(
        response.data?['error']?.toString() ??
            'No se pudo actualizar el usuario.',
      );
    }
  }

  /// Habilita o deshabilita el acceso del usuario sin eliminar su perfil.
  Future<void> setUserStatus(String userId, bool isActive) async {
    final response = await _client.functions.invoke(
      'admin-update-user',
      body: {'user_id': userId, 'is_active': isActive},
    );

    if (response.status >= 400) {
      throw Exception(
        response.data?['error']?.toString() ??
            'No se pudo cambiar el estado del usuario.',
      );
    }
  }

  Future<void> deleteUser(String userId) async {
    final response = await _client.functions.invoke(
      'admin-delete-user',
      body: {'user_id': userId},
    );

    if (response.status >= 400) {
      throw Exception(
        response.data?['error']?.toString() ??
            'No se pudo eliminar el usuario.',
      );
    }
  }

  // ---------------------------------------------------------------------
  // 3. Catálogo de Especies (CRUD completo)
  // ---------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> getSpeciesList() async {
    try {
      final response = await _client
          .from('species')
          .select(
            'id, name_common, name_scientific, description, image_url, habitat, created_at',
          )
          .order('name_common', ascending: true);

      final species = List<Map<String, dynamic>>.from(response);
      final speciesIds = species
          .map((item) => item['id'])
          .whereType<num>()
          .map((id) => id.toInt())
          .toSet()
          .toList();
      final sightingCounts = await _getSpeciesSightingCounts(speciesIds);

      for (final item in species) {
        final id = (item['id'] as num?)?.toInt();
        item['sightings_count'] = id == null ? 0 : sightingCounts[id] ?? 0;
      }

      return species;
    } catch (e) {
      debugPrint('[AdminService] Error en getSpeciesList: $e');
      rethrow;
    }
  }

  Future<Map<int, int>> _getSpeciesSightingCounts(List<int> speciesIds) async {
    if (speciesIds.isEmpty) return {};

    const pageSize = 500;
    final counts = <int, int>{};
    for (var offset = 0; ; offset += pageSize) {
      final response = await _client
          .from('detections')
          .select('species_id')
          .inFilter('species_id', speciesIds)
          .order('id', ascending: true)
          .range(offset, offset + pageSize - 1);
      final page = List<Map<String, dynamic>>.from(response);

      for (final detection in page) {
        final speciesId = (detection['species_id'] as num?)?.toInt();
        if (speciesId != null) {
          counts.update(speciesId, (count) => count + 1, ifAbsent: () => 1);
        }
      }

      if (page.length < pageSize) break;
    }

    return counts;
  }

  Future<void> createSpecies(Map<String, dynamic> data) async {
    try {
      await _client.from('species').insert(data);
    } catch (e) {
      debugPrint('[AdminService] Error al crear especie: $e');
      rethrow;
    }
  }

  Future<void> updateSpecies(int id, Map<String, dynamic> data) async {
    try {
      await _client.from('species').update(data).eq('id', id);
    } catch (e) {
      debugPrint('[AdminService] Error al actualizar especie #$id: $e');
      rethrow;
    }
  }

  Future<String> uploadSpeciesImage(Uint8List bytes, String extension) async {
    const types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    final contentType = types[extension.toLowerCase()];
    if (contentType == null) {
      throw Exception('Formato no permitido. Usa JPG, PNG o WebP');
    }
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      throw Exception('La imagen supera los 5MB.');
    }
    final path =
        'species/${DateTime.now().millisecondsSinceEpoch}.${extension.toLowerCase()}';
    await _client.storage
        .from('species-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return _client.storage.from('species-images').getPublicUrl(path);
  }

  Future<void> deleteSpecies(int id) async {
    try {
      await _client.from('species').delete().eq('id', id);
    } catch (e) {
      debugPrint('[AdminService] Error al eliminar especie #$id: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------
  // 4. Gestión de Trivias y Logros (Gamificación)
  // ---------------------------------------------------------------------
  Future<AdminPageResult> getTriviasPage({
    required int page,
    int pageSize = 50,
    String search = '',
    String category = '',
    String difficulty = '',
    bool? isActive,
  }) async {
    final from = page * pageSize;
    final to = from + pageSize - 1;

    var countQuery = _client.from('trivias').select('id');
    var dataQuery = _client.from('trivias').select();

    if (search.isNotEmpty) {
      countQuery = countQuery.ilike('question', '%$search%');
      dataQuery = dataQuery.ilike('question', '%$search%');
    }
    if (category.isNotEmpty && category != 'Todas') {
      countQuery = countQuery.eq('category', category);
      dataQuery = dataQuery.eq('category', category);
    }
    if (difficulty.isNotEmpty && difficulty != 'Todas') {
      countQuery = countQuery.eq('difficulty', difficulty);
      dataQuery = dataQuery.eq('difficulty', difficulty);
    }
    if (isActive != null) {
      countQuery = countQuery.eq('is_active', isActive);
      dataQuery = dataQuery.eq('is_active', isActive);
    }

    final countResponse = await countQuery.count(CountOption.exact);
    final dataResponse = await dataQuery
        .order('id', ascending: false)
        .range(from, to);

    return AdminPageResult(
      count: countResponse.count,
      items: List<Map<String, dynamic>>.from(dataResponse),
    );
  }

  Future<AdminPageResult> getAchievementsPage({
    required int page,
    int pageSize = 50,
    String search = '',
  }) async {
    final from = page * pageSize;
    final to = from + pageSize - 1;

    var countQuery = _client.from('achievements').select('id');
    var dataQuery = _client.from('achievements').select();

    if (search.isNotEmpty) {
      countQuery = countQuery.ilike('name', '%$search%');
      dataQuery = dataQuery.ilike('name', '%$search%');
    }

    final countResponse = await countQuery.count(CountOption.exact);
    final dataResponse = await dataQuery
        .order('id', ascending: true)
        .range(from, to);

    return AdminPageResult(
      count: countResponse.count,
      items: List<Map<String, dynamic>>.from(dataResponse),
    );
  }

  Future<void> createTrivia(Map<String, dynamic> data) async {
    await _client.from('trivias').insert(data);
  }

  Future<void> updateTrivia(int id, Map<String, dynamic> data) async {
    await _client.from('trivias').update(data).eq('id', id);
  }

  Future<void> deleteTrivia(int id) async {
    await _client.from('trivias').delete().eq('id', id);
  }

  Future<void> setTriviaActive(int id, bool isActive) async {
    try {
      await _client
          .from('trivias')
          .update({'is_active': isActive})
          .eq('id', id);
    } catch (error, stackTrace) {
      debugPrint(
        '[AdminService] Error al cambiar estado de trivia #$id: $error',
      );
      debugPrint('[AdminService] StackTrace: $stackTrace');
      rethrow;
    }
  }

  Future<void> createAchievement(Map<String, dynamic> data) async {
    await _client.from('achievements').insert(data);
  }

  Future<void> updateAchievement(int id, Map<String, dynamic> data) async {
    final updated = await _client
        .from('achievements')
        .update(data)
        .eq('id', id)
        .select('id');
    if (updated.isEmpty) throw const AchievementNotChangedException();
  }

  Future<void> deleteAchievement(int id) async {
    final deleted = await _client
        .from('achievements')
        .delete()
        .eq('id', id)
        .select('id');
    if (deleted.isEmpty) throw const AchievementNotChangedException();
  }
}
