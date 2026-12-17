import 'package:aidentification_app/mobile/features/gamification/data/models/game_progress_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameProgressModel', () {
    test('moves to each rank at its XP threshold', () {
      expect(GameProgressModel.rankForXp(0).name, 'Novato');
      expect(GameProgressModel.rankForXp(499).level, 1);
      expect(GameProgressModel.rankForXp(500).name, 'Aprendiz');
      expect(GameProgressModel.rankForXp(1999).level, 2);
      expect(GameProgressModel.rankForXp(2000).name, 'Aficionado');
      expect(GameProgressModel.rankForXp(120000).name, 'Leyenda');
    });

    test('calculates progress and remaining XP between ranks', () {
      const progress = GameProgressModel(
        totalXp: 12500,
        masteredQuestions: 0,
        totalAttempts: 0,
        correctAttempts: 0,
      );

      expect(progress.currentRank.name, 'Conocedor');
      expect(progress.nextRank?.name, 'Dedicado');
      expect(progress.xpToNextRank, 7500);
      expect(progress.rankProgress, 0.25);
    });

    test('defaults daily identification count for older summaries', () {
      final progress = GameProgressModel.fromJson({
        'total_xp': 0,
        'mastered_questions': 0,
        'total_attempts': 0,
        'correct_attempts': 0,
      });

      expect(progress.identificationsToday, 0);
    });
  });
}
