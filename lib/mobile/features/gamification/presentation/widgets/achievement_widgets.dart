import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/features/gamification/data/models/achievement_model.dart';
import '/mobile/features/gamification/presentation/screens/achievements_screen.dart';

/// Consulta los logros y avisa si se acaba de obtener alguno.
///
/// Un fallo aquí no debe interrumpir la acción que lo originó, como guardar
/// un avistamiento, por lo que solo se registra. El logro no se pierde: se
/// entrega en la siguiente consulta.
Future<void> announceNewAchievements(BuildContext context) async {
  final List<AchievementModel>? achievements;
  try {
    achievements = await ServiceLocator.achievements.getMyAchievements();
  } catch (error) {
    debugPrint('Error consultando los logros: $error');
    return;
  }
  if (achievements == null || !context.mounted) return;
  showNewAchievements(context, achievements);
}

void showNewAchievements(
  BuildContext context,
  List<AchievementModel> achievements,
) {
  final unlocked = achievements.where((item) => item.newlyUnlocked).toList();
  if (unlocked.isEmpty) return;

  final navigator = Navigator.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 5),
      persist: false,
      content: Row(
        children: [
          const Icon(Icons.emoji_events_rounded, color: Colors.amber),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              unlocked.length == 1
                  ? '¡Logro desbloqueado! ${unlocked.single.name}'
                  : '¡Desbloqueaste ${unlocked.length} logros!',
            ),
          ),
        ],
      ),
      action: SnackBarAction(
        label: 'Ver',
        onPressed: () => navigator.push<void>(
          MaterialPageRoute<void>(builder: (_) => const AchievementsScreen()),
        ),
      ),
    ),
  );
}

class AchievementIcon extends StatelessWidget {
  final AchievementModel achievement;
  final double size;

  const AchievementIcon({required this.achievement, this.size = 50, super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final unlocked = achievement.isUnlocked;
    final icon = Icon(
      switch (achievement.requirementType) {
        'detections' => Icons.photo_camera_rounded,
        'species' => Icons.pets_rounded,
        'trivia_correct' => Icons.quiz_rounded,
        'xp' => Icons.stars_rounded,
        _ => Icons.emoji_events_rounded,
      },
      color: unlocked ? palette.primary : palette.textSecondary,
      size: size * 0.54,
    );
    final iconUrl = achievement.iconUrl;

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: unlocked ? palette.primarySoft : palette.surfaceMuted,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: iconUrl == null || !unlocked
          ? icon
          : CachedNetworkImage(
              imageUrl: iconUrl,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => icon,
            ),
    );
  }
}

class AchievementTile extends StatelessWidget {
  final AchievementModel achievement;

  const AchievementTile({required this.achievement, super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final unlockedAt = achievement.unlockedAt?.toLocal();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: achievement.isUnlocked ? palette.primary : palette.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AchievementIcon(achievement: achievement),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement.name,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (achievement.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    achievement.description,
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ],
                const SizedBox(height: 9),
                if (unlockedAt != null)
                  Text(
                    'Obtenido el ${_date(unlockedAt)}',
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: achievement.progress,
                      minHeight: 7,
                      backgroundColor: palette.surfaceMuted,
                      color: palette.primary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    achievement.progressLabel,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            achievement.isUnlocked
                ? Icons.check_circle_rounded
                : Icons.lock_outline_rounded,
            color: achievement.isUnlocked
                ? palette.success
                : palette.textSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-${date.year}';
}

/// Resumen de logros del perfil. Al tocarlo abre la lista completa.
class AchievementsSummaryCard extends StatelessWidget {
  final List<AchievementModel> achievements;
  final VoidCallback onTap;

  const AchievementsSummaryCard({
    required this.achievements,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final unlocked = achievements.where((item) => item.isUnlocked).toList()
      ..sort((a, b) => b.unlockedAt!.compareTo(a.unlockedAt!));

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${unlocked.length} de ${achievements.length} obtenidos',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (unlocked.isEmpty)
                      Text(
                        'Guarda un avistamiento o juega trivia para obtener '
                        'el primero.',
                        style: TextStyle(color: palette.textSecondary),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final item in unlocked.take(4))
                            Tooltip(
                              message: item.name,
                              child: AchievementIcon(
                                achievement: item,
                                size: 44,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.primary,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
