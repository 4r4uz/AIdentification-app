import '/mobile/features/trivia/data/models/trivia_model.dart';

class DailyTriviaChallengeStatus {
  final DateTime challengeDate;
  final int questionCount;
  final int rewardPoints;
  final int? attemptId;
  final int answeredCount;
  final int correctAnswers;
  final bool isCompleted;
  final int pointsAwarded;

  const DailyTriviaChallengeStatus({
    required this.challengeDate,
    required this.questionCount,
    required this.rewardPoints,
    required this.attemptId,
    required this.answeredCount,
    required this.correctAnswers,
    required this.isCompleted,
    required this.pointsAwarded,
  });

  bool get isAvailable => questionCount == 10 && rewardPoints > 0;
  bool get hasStarted => attemptId != null;

  factory DailyTriviaChallengeStatus.fromJson(Map<String, dynamic> json) {
    return DailyTriviaChallengeStatus(
      challengeDate: DateTime.parse(json['challenge_date'] as String),
      questionCount: (json['question_count'] as num).toInt(),
      rewardPoints: (json['reward_points'] as num).toInt(),
      attemptId: (json['attempt_id'] as num?)?.toInt(),
      answeredCount: (json['answered_count'] as num).toInt(),
      correctAnswers: (json['correct_answers'] as num).toInt(),
      isCompleted: json['is_completed'] as bool,
      pointsAwarded: (json['points_awarded'] as num).toInt(),
    );
  }
}

class DailyTriviaSavedAnswer {
  final int triviaId;
  final int selectedOption;
  final bool isCorrect;
  final int correctAnswer;

  const DailyTriviaSavedAnswer({
    required this.triviaId,
    required this.selectedOption,
    required this.isCorrect,
    required this.correctAnswer,
  });

  factory DailyTriviaSavedAnswer.fromJson(Map<String, dynamic> json) {
    return DailyTriviaSavedAnswer(
      triviaId: (json['trivia_id'] as num).toInt(),
      selectedOption: (json['selected_option'] as num).toInt(),
      isCorrect: json['is_correct'] as bool,
      correctAnswer: (json['correct_answer'] as num).toInt(),
    );
  }
}

class DailyTriviaAttempt {
  final int attemptId;
  final DateTime challengeDate;
  final List<int> questionIds;
  final int rewardPoints;
  final List<DailyTriviaSavedAnswer> answers;
  final int correctAnswers;
  final bool isCompleted;
  final int pointsAwarded;

  const DailyTriviaAttempt({
    required this.attemptId,
    required this.challengeDate,
    required this.questionIds,
    required this.rewardPoints,
    required this.answers,
    required this.correctAnswers,
    required this.isCompleted,
    required this.pointsAwarded,
  });

  factory DailyTriviaAttempt.fromJson(Map<String, dynamic> json) {
    final answers = json['answers'];
    if (answers is! List) {
      throw const FormatException(
        'La respuesta del desafío no contiene una lista de respuestas.',
      );
    }

    return DailyTriviaAttempt(
      attemptId: (json['attempt_id'] as num).toInt(),
      challengeDate: DateTime.parse(json['challenge_date'] as String),
      questionIds: List<int>.from(
        (json['question_ids'] as List).map((id) => (id as num).toInt()),
      ),
      rewardPoints: (json['reward_points'] as num).toInt(),
      answers: answers
          .map(
            (answer) => DailyTriviaSavedAnswer.fromJson(
              Map<String, dynamic>.from(answer as Map),
            ),
          )
          .toList(growable: false),
      correctAnswers: (json['correct_answers'] as num).toInt(),
      isCompleted: json['is_completed'] as bool,
      pointsAwarded: (json['points_awarded'] as num).toInt(),
    );
  }
}

class DailyTriviaQuestion {
  final TriviaModel trivia;

  const DailyTriviaQuestion({required this.trivia});

  factory DailyTriviaQuestion.fromJson(Map<String, dynamic> json) {
    return DailyTriviaQuestion(trivia: TriviaModel.fromJson(json));
  }
}
