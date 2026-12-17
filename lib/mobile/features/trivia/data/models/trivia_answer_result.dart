class TriviaAnswerResult {
  final bool isCorrect;
  final int correctAnswer;
  final int pointsAwarded;
  final int? reviewStage;
  final DateTime? nextReviewAt;
  final int? answeredCount;
  final int? questionCount;
  final bool challengeCompleted;

  const TriviaAnswerResult({
    required this.isCorrect,
    required this.correctAnswer,
    required this.pointsAwarded,
    this.reviewStage,
    this.nextReviewAt,
    this.answeredCount,
    this.questionCount,
    this.challengeCompleted = false,
  });

  factory TriviaAnswerResult.fromJson(Map<String, dynamic> json) {
    final nextReviewAt = json['next_review_at'];

    return TriviaAnswerResult(
      isCorrect: json['is_correct'] as bool,
      correctAnswer: (json['correct_answer'] as num).toInt(),
      pointsAwarded: (json['points_awarded'] as num).toInt(),
      reviewStage: (json['review_stage'] as num?)?.toInt(),
      nextReviewAt: nextReviewAt == null
          ? null
          : DateTime.parse(nextReviewAt as String),
      answeredCount: (json['answered_count'] as num?)?.toInt(),
      questionCount: (json['question_count'] as num?)?.toInt(),
      challengeCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}
