import 'package:material_ui/material_ui.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/features/gamification/data/models/achievement_model.dart';
import '/mobile/features/gamification/presentation/widgets/achievement_widgets.dart';
import '/mobile/widgets/common_widgets.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late Future<List<AchievementModel>?> _achievementsFuture;

  @override
  void initState() {
    super.initState();
    _achievementsFuture = ServiceLocator.achievements.getMyAchievements();
  }

  void _reload() {
    setState(() {
      _achievementsFuture = ServiceLocator.achievements.getMyAchievements();
    });
  }

  Future<void> _refresh() async {
    _reload();
    try {
      await _achievementsFuture;
    } catch (_) {
      // El FutureBuilder muestra el error con la opción de reintentar.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logros'),
        backgroundColor: context.palette.primarySoft,
      ),
      body: FutureBuilder<List<AchievementModel>?>(
        future: _achievementsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingIndicator(message: 'Cargando tus logros...');
          }
          if (snapshot.hasError) {
            return EmptyStateWidget(
              icon: Icons.cloud_off_outlined,
              title: 'No se pudieron cargar los logros',
              message: 'Revisa tu conexión e inténtalo de nuevo.',
              buttonText: 'Reintentar',
              onButtonPressed: _reload,
            );
          }

          final achievements = snapshot.data;
          if (achievements == null) {
            return const EmptyStateWidget(
              icon: Icons.person_outline_rounded,
              title: 'Inicia sesión para ver tus logros',
              message: 'Los logros se guardan en tu cuenta.',
            );
          }
          if (achievements.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.emoji_events_outlined,
              title: 'Aún no hay logros disponibles',
              message: 'Vuelve más adelante para revisar las nuevas metas.',
            );
          }
          return _buildList(context, achievements);
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, List<AchievementModel> achievements) {
    final unlocked = achievements.where((item) => item.isUnlocked);
    final pending = achievements.where((item) => !item.isUnlocked);

    return RefreshIndicator(
      onRefresh: _refresh,
      color: context.palette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${unlocked.length} de ${achievements.length} obtenidos',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          for (final achievement in [...unlocked, ...pending])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AchievementTile(achievement: achievement),
            ),
        ],
      ),
    );
  }
}
