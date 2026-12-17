class GameRank {
  final int level;
  final String name;
  final int minimumXp;

  const GameRank({
    required this.level,
    required this.name,
    required this.minimumXp,
  });
}

class GameProgressModel {
  static const ranks = <GameRank>[
    GameRank(level: 1, name: 'Novato', minimumXp: 0),
    GameRank(level: 2, name: 'Aprendiz', minimumXp: 500),
    GameRank(level: 3, name: 'Aficionado', minimumXp: 2000),
    GameRank(level: 4, name: 'Entusiasta', minimumXp: 5000),
    GameRank(level: 5, name: 'Conocedor', minimumXp: 10000),
    GameRank(level: 6, name: 'Dedicado', minimumXp: 20000),
    GameRank(level: 7, name: 'Experto', minimumXp: 35000),
    GameRank(level: 8, name: 'Veterano', minimumXp: 55000),
    GameRank(level: 9, name: 'Maestro', minimumXp: 80000),
    GameRank(level: 10, name: 'Leyenda', minimumXp: 120000),
  ];

  final int totalXp;
  final int masteredQuestions;
  final int totalAttempts;
  final int correctAttempts;
  final int identificationsToday;

  const GameProgressModel({
    required this.totalXp,
    required this.masteredQuestions,
    required this.totalAttempts,
    required this.correctAttempts,
    this.identificationsToday = 0,
  });

  factory GameProgressModel.fromJson(Map<String, dynamic> json) {
    return GameProgressModel(
      totalXp: (json['total_xp'] as num).toInt(),
      masteredQuestions: (json['mastered_questions'] as num).toInt(),
      totalAttempts: (json['total_attempts'] as num).toInt(),
      correctAttempts: (json['correct_attempts'] as num).toInt(),
      identificationsToday:
          (json['identifications_today'] as num?)?.toInt() ?? 0,
    );
  }

  static GameRank rankForXp(int totalXp) {
    return ranks.lastWhere((rank) => totalXp >= rank.minimumXp);
  }

  GameRank get currentRank => rankForXp(totalXp);

  GameRank? get nextRank {
    final nextIndex = currentRank.level;
    return nextIndex < ranks.length ? ranks[nextIndex] : null;
  }

  double get rankProgress {
    final next = nextRank;
    if (next == null) return 1;
    final xpInRank = totalXp - currentRank.minimumXp;
    final xpRequired = next.minimumXp - currentRank.minimumXp;
    return (xpInRank / xpRequired).clamp(0, 1).toDouble();
  }

  int get xpToNextRank {
    final next = nextRank;
    return next == null ? 0 : next.minimumXp - totalXp;
  }

  factory GameProgressModel.empty() => const GameProgressModel(
    totalXp: 0,
    masteredQuestions: 0,
    totalAttempts: 0,
    correctAttempts: 0,
  );
}
