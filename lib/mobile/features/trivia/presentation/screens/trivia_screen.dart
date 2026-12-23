import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '/mobile/core/service_locator.dart';
import '/mobile/core/theme/app_theme.dart';
import '/mobile/core/theme/colors.dart';
import '/mobile/features/auth/presentation/screens/login_screen.dart';
import '/mobile/features/trivia/data/models/daily_trivia_challenge.dart';
import '/mobile/features/trivia/data/models/trivia_model.dart';
import '/mobile/widgets/common_widgets.dart';

class TriviaScreen extends StatefulWidget {
  const TriviaScreen({super.key});

  @override
  State<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends State<TriviaScreen> {
  final _triviaService = ServiceLocator.trivia;
  final _authService = ServiceLocator.auth;

  List<TriviaModel> _allTrivias = [];
  List<TriviaModel> _trivias = [];
  DailyTriviaChallengeStatus? _dailyChallengeStatus;
  List<int?> _correctAnswerIndexes = [];
  List<int> _pointsAwardedByQuestion = [];
  List<DateTime?> _nextReviewAtByQuestion = [];
  int _elapsedSeconds = 0;
  int _currentIndex = 0;
  int _score = 0;
  int _correctAnswers = 0;
  int? _selectedAnswerIndex;
  List<int?> _selectedAnswers = [];
  bool _isLoading = true;
  bool _isInGame = false;
  bool _isShowingResults = false;
  bool _isReviewingResults = false;
  bool _isDailyChallenge = false;
  bool _isStartingDailyChallenge = false;
  int? _dailyAttemptId;
  bool _isAnswered = false;
  bool _isSubmittingAnswer = false;
  bool? _isCorrect;
  bool _gameFinished = false;
  bool _isConfirmingGameExit = false;
  String? _loadError;
  final Stopwatch _gameStopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _loadTrivias();
  }

  Future<void> _loadTrivias() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final trivias = await _triviaService.getAllTrivias();
      final dailyChallengeStatus = _authService.currentUser == null
          ? null
          : await _triviaService.getDailyChallengeStatus();
      if (!mounted) return;
      setState(() {
        _allTrivias = trivias;
        _dailyChallengeStatus = dailyChallengeStatus;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading trivias: $error');
      if (mounted) {
        setState(() {
          _loadError = error.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openLogin() async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => const LoginScreen()));
    if (mounted) await _loadTrivias();
  }

  String _normalizeDifficulty(String value) {
    return value.trim().toLowerCase();
  }

  String _difficultyLabel(String difficulty) {
    return switch (difficulty) {
      'facil' => 'Fácil',
      'medio' => 'Media',
      'dificil' => 'Difícil',
      _ => difficulty,
    };
  }

  void _startPractice() {
    final questions = List<TriviaModel>.from(_allTrivias)..shuffle();
    final selectedQuestions = questions.take(10).toList(growable: false);
    if (selectedQuestions.isEmpty) return;
    _beginGame(selectedQuestions);
  }

  Future<void> _startDailyChallenge() async {
    if (_isStartingDailyChallenge || _authService.currentUser == null) return;
    setState(() => _isStartingDailyChallenge = true);

    try {
      final attempt = await _triviaService.startDailyChallenge();
      if (!mounted) return;
      if (attempt.isCompleted) {
        setState(() {
          _dailyChallengeStatus = _statusForAttempt(attempt);
          _isStartingDailyChallenge = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ya completaste el desafío diario de hoy.'),
          ),
        );
        return;
      }

      final dailyQuestions = await _triviaService.getDailyChallengeQuestions(
        attempt.attemptId,
      );
      if (!mounted) return;
      if (dailyQuestions.length != attempt.questionIds.length ||
          dailyQuestions.length != 10) {
        throw const FormatException(
          'El desafío diario no tiene sus 10 preguntas disponibles.',
        );
      }
      final questionsById = {
        for (final question in dailyQuestions)
          question.trivia.id: question.trivia,
      };
      final selectedQuestions = attempt.questionIds
          .map((id) {
            final question = questionsById[id];
            if (question == null) {
              throw const FormatException(
                'No se pudo cargar una pregunta del desafío diario.',
              );
            }
            return question;
          })
          .toList(growable: false);

      setState(() {
        _dailyChallengeStatus = _statusForAttempt(attempt);
        _isStartingDailyChallenge = false;
      });
      _beginGame(
        selectedQuestions,
        isDailyChallenge: true,
        dailyAttemptId: attempt.attemptId,
        savedAnswers: attempt.answers,
        previousCorrectAnswers: attempt.correctAnswers,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isStartingDailyChallenge = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo iniciar el desafío diario: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  DailyTriviaChallengeStatus _statusForAttempt(DailyTriviaAttempt attempt) {
    return DailyTriviaChallengeStatus(
      challengeDate: attempt.challengeDate,
      questionCount: attempt.questionIds.length,
      rewardPoints: attempt.rewardPoints,
      attemptId: attempt.attemptId,
      answeredCount: attempt.answers.length,
      correctAnswers: attempt.correctAnswers,
      isCompleted: attempt.isCompleted,
      pointsAwarded: attempt.pointsAwarded,
    );
  }

  void _beginGame(
    List<TriviaModel> selectedQuestions, {
    bool isDailyChallenge = false,
    int? dailyAttemptId,
    List<DailyTriviaSavedAnswer> savedAnswers = const [],
    int previousCorrectAnswers = 0,
  }) {
    final selectedAnswers = List<int?>.filled(selectedQuestions.length, null);
    final correctAnswerIndexes = List<int?>.filled(
      selectedQuestions.length,
      null,
    );
    for (final answer in savedAnswers) {
      final index = selectedQuestions.indexWhere(
        (question) => question.id == answer.triviaId,
      );
      if (index < 0) {
        throw const FormatException(
          'Una respuesta guardada no pertenece a este desafío.',
        );
      }
      selectedAnswers[index] = answer.selectedOption;
      correctAnswerIndexes[index] = answer.correctAnswer;
    }
    final firstUnanswered = selectedAnswers.indexWhere(
      (answer) => answer == null,
    );
    if (firstUnanswered < 0) {
      throw const FormatException(
        'El desafío aparece incompleto, pero no quedan preguntas por responder.',
      );
    }

    setState(() {
      _trivias = selectedQuestions;
      _currentIndex = firstUnanswered;
      _score = 0;
      _correctAnswers = previousCorrectAnswers;
      _selectedAnswerIndex = null;
      _selectedAnswers = selectedAnswers;
      _correctAnswerIndexes = correctAnswerIndexes;
      _pointsAwardedByQuestion = List<int>.filled(selectedQuestions.length, 0);
      _nextReviewAtByQuestion = List<DateTime?>.filled(
        selectedQuestions.length,
        null,
      );
      _isAnswered = false;
      _isSubmittingAnswer = false;
      _isCorrect = null;
      _gameFinished = false;
      _isShowingResults = false;
      _isReviewingResults = false;
      _isInGame = true;
      _isDailyChallenge = isDailyChallenge;
      _dailyAttemptId = dailyAttemptId;
      _elapsedSeconds = 0;
    });
    _gameStopwatch
      ..reset()
      ..start();
  }

  Future<void> _handleAnswer(int selectedIndex) async {
    if (_isAnswered || _isSubmittingAnswer || _gameFinished) return;

    setState(() {
      _isSubmittingAnswer = true;
      _selectedAnswerIndex = selectedIndex;
      _selectedAnswers[_currentIndex] = selectedIndex;
    });

    try {
      final currentTrivia = _trivias[_currentIndex];
      final dailyAttemptId = _dailyAttemptId;
      final result = _isDailyChallenge
          ? await _triviaService.submitDailyAnswer(
              attemptId:
                  dailyAttemptId ??
                  (throw StateError('Falta el intento del desafío diario.')),
              triviaId: currentTrivia.id,
              selectedOption: selectedIndex,
            )
          : await _triviaService.submitAnswer(currentTrivia.id, selectedIndex);
      if (!mounted) return;
      setState(() {
        _isSubmittingAnswer = false;
        _isAnswered = true;
        _isCorrect = result.isCorrect;
        _correctAnswerIndexes[_currentIndex] = result.correctAnswer;
        _pointsAwardedByQuestion[_currentIndex] = result.pointsAwarded;
        _nextReviewAtByQuestion[_currentIndex] = result.nextReviewAt;
        if (result.isCorrect) _correctAnswers++;
        _score += result.isCorrect ? 5 : 0;
      });
      unawaited(_refreshTriviaProgress(refreshChallenge: _isDailyChallenge));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmittingAnswer = false;
        _selectedAnswerIndex = null;
        _selectedAnswers[_currentIndex] = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo comprobar la respuesta: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _refreshTriviaProgress({bool refreshChallenge = false}) async {
    if (!refreshChallenge || _authService.currentUser == null) return;
    try {
      final dailyChallenge = await _triviaService.getDailyChallengeStatus();
      if (!mounted) return;
      setState(() {
        _dailyChallengeStatus = dailyChallenge;
      });
    } catch (error) {
      debugPrint('Error refreshing trivia progress: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'La respuesta se guardó, pero no se pudo actualizar el desafío diario: $error',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _advanceQuestion() {
    if (!_isAnswered || _isSubmittingAnswer || _gameFinished) return;
    if (_currentIndex < _trivias.length - 1) {
      setState(() {
        _currentIndex++;
        _isAnswered = false;
        _isCorrect = null;
        _selectedAnswerIndex = null;
      });
    } else {
      _finishGame();
    }
  }

  void _finishGame() {
    if (_gameFinished || !mounted) return;
    _gameStopwatch.stop();
    setState(() {
      _gameFinished = true;
      _isInGame = false;
      _isShowingResults = true;
      _isReviewingResults = false;
      _elapsedSeconds = _gameStopwatch.elapsed.inSeconds;
    });
    unawaited(_refreshTriviaProgress(refreshChallenge: _isDailyChallenge));
  }

  void _returnToConfiguration() {
    _gameStopwatch.stop();
    setState(() {
      _isInGame = false;
      _gameFinished = false;
      _isShowingResults = false;
      _isReviewingResults = false;
      _isAnswered = false;
      _isCorrect = null;
      _selectedAnswerIndex = null;
      _isDailyChallenge = false;
      _dailyAttemptId = null;
    });
  }

  Future<void> _confirmExitGame() async {
    if (_isConfirmingGameExit || !_isInGame) return;
    _isConfirmingGameExit = true;
    _gameStopwatch.stop();

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Salir de la partida?'),
        content: const Text(
          'Si sales ahora, perderás el progreso y los resultados de esta partida.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Seguir jugando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.error,
            ),
            child: const Text('Salir'),
          ),
        ],
      ),
    );

    _isConfirmingGameExit = false;
    if (!mounted) return;
    if (shouldExit == true) {
      Navigator.of(context).pop();
      return;
    }

    if (_isInGame && !_gameFinished) {
      _gameStopwatch.start();
    }
  }

  void _handlePopAttempt(bool didPop) {
    if (didPop) return;
    if (_isReviewingResults) {
      _showResultSummary();
    } else if (_isInGame) {
      _confirmExitGame();
    }
  }

  void _showReviewResults() {
    setState(() => _isReviewingResults = true);
  }

  void _showResultSummary() {
    setState(() => _isReviewingResults = false);
  }

  String _formatElapsedTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !_isInGame && !_isReviewingResults,
      onPopInvokedWithResult: (didPop, _) => _handlePopAttempt(didPop),
      child: Scaffold(
        appBar: _isInGame
            ? null
            : AppBar(
                title: Text(
                  _isShowingResults
                      ? (_isReviewingResults
                            ? 'Revisar resultados'
                            : 'Resultados')
                      : 'Trivia',
                ),
                backgroundColor: context.palette.primarySoft,
                leading: _isReviewingResults
                    ? IconButton(
                        tooltip: 'Volver a resultados',
                        onPressed: _showResultSummary,
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    : null,
              ),
        body: SafeArea(
          child: _isLoading
              ? const LoadingIndicator(message: 'Cargando preguntas...')
              : _loadError != null
              ? EmptyStateWidget(
                  icon: Icons.cloud_off_outlined,
                  title: 'No se pudieron cargar las preguntas',
                  message: _loadError,
                  buttonText: 'Reintentar',
                  onButtonPressed: _loadTrivias,
                )
              : _allTrivias.isEmpty
              ? const EmptyStateWidget(
                  icon: Icons.quiz_outlined,
                  title: 'No hay trivias disponibles',
                )
              : _isInGame
              ? _buildGame(context)
              : _isShowingResults
              ? (_isReviewingResults
                    ? _buildResultsReview(context)
                    : _buildResultsSummary(context))
              : _buildConfiguration(context),
        ),
      ),
    );
  }

  Widget _buildResultsSummary(BuildContext context) {
    final total = _trivias.length;
    final incorrect = _selectedAnswers.indexed.where((entry) {
      final (index, answer) = entry;
      final correctAnswer = _correctAnswerIndexes[index];
      return answer != null && correctAnswer != null && answer != correctAnswer;
    }).length;
    final unanswered = total - _correctAnswers - incorrect;
    final accuracy = total == 0 ? 0 : (_correctAnswers * 100 ~/ total);
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: palette.border),
            boxShadow: [
              BoxShadow(
                color: palette.textPrimary.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  color: palette.primary,
                  size: 44,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isDailyChallenge
                    ? 'Desafío diario completado'
                    : _correctAnswers == total
                    ? '¡Excelente trabajo!'
                    : 'Partida completada',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '$_correctAnswers / $total',
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 54,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$accuracy% de precisión',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                _isDailyChallenge
                    ? 'Desafío diario · $_score XP'
                    : 'Práctica libre · sin XP',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_authService.currentUser == null) ...[
                const SizedBox(height: 8),
                Text(
                  'Inicia sesión para sincronizar tus repasos. '
                  'La práctica no entrega XP.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary, fontSize: 13),
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ResultMetric(
                    icon: Icons.check_rounded,
                    value: '$_correctAnswers',
                    label: 'Correctas',
                    color: palette.success,
                  ),
                  _ResultMetric(
                    icon: Icons.close_rounded,
                    value: '$incorrect',
                    label: 'Incorrectas',
                    color: palette.error,
                  ),
                  if (unanswered > 0)
                    _ResultMetric(
                      icon: Icons.remove_rounded,
                      value: '$unanswered',
                      label: 'Sin responder',
                      color: palette.textSecondary,
                    ),
                  _ResultMetric(
                    icon: Icons.schedule_rounded,
                    value: _formatElapsedTime(_elapsedSeconds),
                    label: 'Tiempo',
                    color: palette.primary,
                  ),
                  _ResultMetric(
                    icon: Icons.stars_rounded,
                    value: '$_score',
                    label: _isDailyChallenge ? 'XP del reto' : 'XP',
                    color: palette.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            onPressed: _startPractice,
            icon: const Icon(Icons.replay_rounded),
            label: Text(
              _isDailyChallenge ? 'Practicar sin XP' : 'Nueva práctica',
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 54,
          child: OutlinedButton.icon(
            onPressed: _showReviewResults,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Revisar resultados'),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: _returnToConfiguration,
          child: const Text('Volver a Trivia'),
        ),
      ],
    );
  }

  Widget _buildResultsReview(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      itemCount: _trivias.length + 1,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: context.palette.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$_correctAnswers correctas de ${_trivias.length}. '
              'Revisa tus respuestas y la opción correcta.',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }

        final questionIndex = index - 1;
        final trivia = _trivias[questionIndex];
        final selectedAnswer = _selectedAnswers[questionIndex];
        final correctAnswer = _correctAnswerIndexes[questionIndex];
        final isCorrect =
            selectedAnswer != null && selectedAnswer == correctAnswer;
        final wasAnswered = selectedAnswer != null;
        final statusColor = !wasAnswered
            ? context.palette.textSecondary
            : isCorrect
            ? context.palette.success
            : context.palette.error;

        return Container(
          padding: const EdgeInsets.all(17),
          decoration: AppTheme.cardDecoration(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      !wasAnswered
                          ? Icons.remove_rounded
                          : isCorrect
                          ? Icons.check_rounded
                          : Icons.close_rounded,
                      color: statusColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pregunta ${questionIndex + 1}',
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    wasAnswered
                        ? (isCorrect ? 'Correcta' : 'Incorrecta')
                        : 'Sin responder',
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                trivia.question,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (wasAnswered)
                _ReviewAnswer(
                  label: 'Tu respuesta',
                  text: trivia.options[selectedAnswer],
                  isCorrect: isCorrect,
                  isNeutral: false,
                ),
              if (wasAnswered &&
                  correctAnswer != null &&
                  selectedAnswer != correctAnswer) ...[
                const SizedBox(height: 8),
                _ReviewAnswer(
                  label: 'Respuesta correcta',
                  text: trivia.options[correctAnswer],
                  isCorrect: true,
                  isNeutral: !wasAnswered,
                ),
              ],
              if ((trivia.explanation ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(trivia.explanation!, style: AppTheme.bodyStyle(context)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildConfiguration(BuildContext context) {
    final practiceCount = _allTrivias.length < 10 ? _allTrivias.length : 10;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text('Elige cómo jugar', style: AppTheme.titleStyle(context)),
        const SizedBox(height: 6),
        Text(
          'Un reto para ganar XP o práctica libre.',
          style: AppTheme.bodyStyle(context),
        ),
        const SizedBox(height: 22),
        _buildDailyChallengeCard(context),
        const SizedBox(height: 14),
        _buildPracticeCard(context, practiceCount),
      ],
    );
  }

  Widget _buildPracticeCard(BuildContext context, int practiceCount) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shuffle_rounded, color: palette.primary, size: 23),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Modo práctica',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '0 XP',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$practiceCount preguntas al azar · sin repetir en cada partida',
            style: TextStyle(color: palette.textSecondary, height: 1.35),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _startPractice,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Empezar práctica'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyChallengeCard(BuildContext context) {
    final status = _dailyChallengeStatus;
    final authenticated = _authService.currentUser != null;
    final palette = context.palette;
    final String subtitle;
    final String buttonLabel;

    if (!authenticated) {
      subtitle = 'Mismo para todos · 10 preguntas · 25 XP · 1 intento al día';
      buttonLabel = 'Inicia sesión para participar';
    } else if (status == null || !status.isAvailable) {
      subtitle = status == null
          ? 'No se pudo consultar el desafío diario.'
          : 'Se necesitan 10 preguntas activas. '
                'Disponibles: ${status.questionCount}.';
      buttonLabel = 'No disponible hoy';
    } else if (status.isCompleted) {
      subtitle =
          'Completado · ${status.correctAnswers}/${status.questionCount} '
          'correctas · +${status.pointsAwarded} XP';
      buttonLabel = 'Desafío completado';
    } else if (status.hasStarted) {
      subtitle =
          'Mismo desafío para todos · ${status.answeredCount}/'
          '${status.questionCount} respondidas';
      buttonLabel = _isStartingDailyChallenge
          ? 'Abriendo desafío...'
          : 'Continuar desafío · ${status.rewardPoints} XP';
    } else {
      subtitle =
          'Mismo para todos · 10 preguntas · ${status.rewardPoints} XP · '
          '1 intento al día';
      buttonLabel = _isStartingDailyChallenge
          ? 'Abriendo desafío...'
          : 'Jugar desafío diario';
    }

    final VoidCallback? onPressed = !authenticated
        ? _openLogin
        : status != null &&
              status.isAvailable &&
              !status.isCompleted &&
              !_isStartingDailyChallenge
        ? _startDailyChallenge
        : null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.primarySoft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.today_rounded, color: palette.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Desafío diario de Trivia',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: TextStyle(color: palette.textSecondary, height: 1.35),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(
                status?.isCompleted == true
                    ? Icons.check_circle_outline_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }

  String _nextReviewLabel(DateTime? nextReviewAt) {
    if (nextReviewAt == null) return '';
    final remaining = nextReviewAt.difference(DateTime.now());
    if (remaining.inDays >= 1) return '${remaining.inDays} d';
    if (remaining.inHours >= 1) return '${remaining.inHours} h';
    return '${remaining.inMinutes.clamp(1, 59)} min';
  }

  Widget _buildGame(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            context.palette.primarySoft.withValues(alpha: 0.55),
            context.palette.background,
            context.palette.background,
          ],
          stops: const [0, 0.38, 1],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: _buildProgressIndicator(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildQuestionCard(),
                    const SizedBox(height: 18),
                    _buildAnswers(),
                    if (_isSubmittingAnswer) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(),
                      const SizedBox(height: 8),
                      const Center(child: Text('Comprobando respuesta...')),
                    ],
                    if (_isAnswered) ...[
                      const SizedBox(height: 4),
                      _AnswerFeedback(
                        isCorrect: _isCorrect!,
                        message: _answerFeedbackMessage(),
                        explanation: _trivias[_currentIndex].explanation,
                        nextReviewLabel: _nextReviewLabel(
                          _nextReviewAtByQuestion[_currentIndex],
                        ),
                        nextButtonLabel: _currentIndex == _trivias.length - 1
                            ? 'Ver resultados'
                            : 'Siguiente pregunta',
                        onContinue: _advanceQuestion,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _answerFeedbackMessage() {
    if (!_isCorrect!) {
      return 'No fue esta vez. La respuesta correcta está marcada en verde.';
    }
    if (_authService.currentUser == null) {
      return '¡Correcto! Inicia sesión para sincronizar tus repasos.';
    }
    if (_pointsAwardedByQuestion[_currentIndex] > 0) {
      return '¡Correcto! Ganaste '
          '${_pointsAwardedByQuestion[_currentIndex]} XP.';
    }
    if (_isDailyChallenge) {
      return '¡Correcto! Completa las 10 preguntas para recibir el XP diario.';
    }
    return '¡Correcto! Esta respuesta quedó registrada; sigue practicando '
        'para reforzar tu memoria. La práctica no entrega XP.';
  }

  Widget _buildProgressIndicator(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: palette.surface.withValues(alpha: 0.85),
                shape: BoxShape.circle,
                border: Border.all(color: palette.border),
              ),
              child: IconButton(
                tooltip: 'Salir de la partida',
                onPressed: _confirmExitGame,
                padding: EdgeInsets.zero,
                icon: Icon(Icons.arrow_back_rounded, color: palette.primary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'Pregunta ${_currentIndex + 1} de ${_trivias.length}',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: (_currentIndex + 1) / _trivias.length,
                      backgroundColor: palette.surface,
                      color: palette.primary,
                      minHeight: 7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ],
    );
  }

  Widget _buildQuestionCard() {
    final trivia = _trivias[_currentIndex];
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 21, 22, 25),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.textPrimary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildDifficultyBadge(context, trivia.difficulty),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _isDailyChallenge ? 'XP al completar' : 'Práctica · sin XP',
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            trivia.question,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAnswers() {
    final trivia = _trivias[_currentIndex];
    const optionLetters = ['A', 'B', 'C', 'D', 'E', 'F'];

    return Column(
      children: List.generate(trivia.options.length, (index) {
        final correctAnswer = _correctAnswerIndexes[_currentIndex];
        final isCorrectOption = correctAnswer != null && index == correctAnswer;
        final isSelectedOption = index == _selectedAnswerIndex;
        final isRevealedCorrect = _isAnswered && isCorrectOption;
        final isRevealedIncorrect =
            _isAnswered && isSelectedOption && !_isCorrect!;
        final palette = context.palette;
        final backgroundColor = isRevealedCorrect
            ? palette.success
            : isRevealedIncorrect
            ? palette.error
            : palette.surface.withValues(alpha: 0.55);
        final foregroundColor = isRevealedCorrect || isRevealedIncorrect
            ? Colors.white
            : palette.textPrimary;
        final borderColor = isRevealedCorrect
            ? palette.success
            : isRevealedIncorrect
            ? palette.error
            : palette.border;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              onTap: _isAnswered || _isSubmittingAnswer
                  ? null
                  : () => _handleAnswer(index),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                constraints: const BoxConstraints(minHeight: 58),
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Center(
                        child: Icon(
                          isRevealedCorrect
                              ? Icons.check_rounded
                              : isRevealedIncorrect
                              ? Icons.close_rounded
                              : null,
                          color: foregroundColor,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (!_isAnswered ||
                        (!isRevealedCorrect && !isRevealedIncorrect)) ...[
                      Text(
                        index < optionLetters.length
                            ? optionLetters[index]
                            : '${index + 1}',
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        trivia.options[index],
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: 16,
                          fontWeight: isRevealedCorrect || isRevealedIncorrect
                              ? FontWeight.w700
                              : FontWeight.w500,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDifficultyBadge(BuildContext context, String difficulty) {
    final color = switch (_normalizeDifficulty(difficulty)) {
      'facil' => context.palette.success,
      'medio' => context.palette.primary,
      'dificil' => context.palette.error,
      _ => context.palette.textSecondary,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _difficultyLabel(_normalizeDifficulty(difficulty)).toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimary,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _ResultMetric({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 86),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewAnswer extends StatelessWidget {
  final String label;
  final String text;
  final bool isCorrect;
  final bool isNeutral;

  const _ReviewAnswer({
    required this.label,
    required this.text,
    required this.isCorrect,
    required this.isNeutral,
  });

  @override
  Widget build(BuildContext context) {
    final color = isNeutral
        ? context.palette.primary
        : isCorrect
        ? context.palette.success
        : context.palette.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            text,
            style: TextStyle(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnswerFeedback extends StatelessWidget {
  final bool isCorrect;
  final String message;
  final String? explanation;
  final String nextReviewLabel;
  final String nextButtonLabel;
  final VoidCallback onContinue;

  const _AnswerFeedback({
    required this.isCorrect,
    required this.message,
    required this.explanation,
    required this.nextReviewLabel,
    required this.nextButtonLabel,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = isCorrect ? palette.success : palette.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (nextReviewLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Próximo repaso: $nextReviewLabel',
              style: TextStyle(color: palette.textSecondary),
            ),
          ],
          if (explanation != null && explanation!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              explanation!,
              style: TextStyle(color: palette.textPrimary, height: 1.35),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: onContinue,
              icon: Icon(
                isCorrect ? Icons.arrow_forward_rounded : Icons.school_rounded,
              ),
              label: Text(nextButtonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
