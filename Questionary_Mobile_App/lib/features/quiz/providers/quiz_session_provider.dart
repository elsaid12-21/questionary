import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/services/activity_log.dart';
import '../data/quiz_api.dart';
import '../data/quiz_models.dart';
import 'quiz_providers.dart';

/// Phases of a single quiz/exam screen lifecycle.
enum QuizSessionPhase {
  loading,
  playing,
  submitting,
  result,
  failed,
}

class QuizSessionState {
  const QuizSessionState({
    this.phase = QuizSessionPhase.loading,
    this.session,
    this.answers = const {},
    this.currentIndex = 0,
    this.startTime,
    this.result,
    this.error,
    this.isRevision = false,
  });

  final QuizSessionPhase phase;
  final QuizSession? session;

  /// Selected answer per question id. -1 means "skipped".
  final Map<String, int> answers;
  final int currentIndex;
  final DateTime? startTime;
  final QuizResult? result;
  final String? error;
  final bool isRevision;

  QuizQuestion? get currentQuestion {
    final s = session;
    if (s == null || s.questions.isEmpty) return null;
    final i = currentIndex.clamp(0, s.questions.length - 1);
    return s.questions[i];
  }

  int get totalQuestions => session?.questions.length ?? 0;
  int get answeredCount =>
      answers.values.where((v) => v >= 0).length;

  bool get isLastQuestion =>
      session != null && currentIndex >= session!.questions.length - 1;

  QuizSessionState copyWith({
    QuizSessionPhase? phase,
    QuizSession? session,
    Map<String, int>? answers,
    int? currentIndex,
    DateTime? startTime,
    QuizResult? result,
    String? error,
    bool? isRevision,
    bool clearError = false,
    bool clearResult = false,
  }) {
    return QuizSessionState(
      phase: phase ?? this.phase,
      session: session ?? this.session,
      answers: answers ?? this.answers,
      currentIndex: currentIndex ?? this.currentIndex,
      startTime: startTime ?? this.startTime,
      result: clearResult ? null : (result ?? this.result),
      error: clearError ? null : (error ?? this.error),
      isRevision: isRevision ?? this.isRevision,
    );
  }
}

/// Owns the runtime state for an active quiz/exam screen.
///
/// Hosts a state machine:
///   loading → playing → submitting → result
///                      ↘ failed (recoverable; user can retry)
class QuizSessionController extends StateNotifier<QuizSessionState> {
  QuizSessionController(this._ref, this._setId)
      : super(const QuizSessionState()) {
    start();
  }

  final Ref _ref;
  final String _setId;

  QuizApi get _api => _ref.read(quizApiProvider);

  Future<void> start() async {
    state = const QuizSessionState(phase: QuizSessionPhase.loading);
    try {
      developer.log('quiz/start setId=$_setId', name: 'QuizSession');
      final session = await _api.startQuiz(setId: _setId);
      _bootSession(session, isRevision: false);
    } on ApiException catch (e) {
      developer.log('quiz/start failed: ${e.message}', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.failed,
        error: e.message,
      );
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('quiz/start failed: $msg', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.failed,
        error: msg,
      );
    }
  }

  void _bootSession(QuizSession session, {required bool isRevision}) {
    state = QuizSessionState(
      phase: QuizSessionPhase.playing,
      session: session,
      answers: {
        for (final q in session.questions) q.questionId: -1,
      },
      currentIndex: 0,
      startTime: DateTime.now(),
      isRevision: isRevision,
    );
  }

  void selectAnswer(int answerIndex) {
    final s = state.session;
    if (s == null) return;
    final q = state.currentQuestion;
    if (q == null) return;
    final next = Map<String, int>.from(state.answers);
    next[q.questionId] = answerIndex;
    state = state.copyWith(answers: next);
  }

  void next() {
    final s = state.session;
    if (s == null) return;
    if (state.currentIndex < s.questions.length - 1) {
      state = state.copyWith(currentIndex: state.currentIndex + 1);
    }
  }

  void previous() {
    if (state.currentIndex > 0) {
      state = state.copyWith(currentIndex: state.currentIndex - 1);
    }
  }

  void jumpTo(int index) {
    final s = state.session;
    if (s == null) return;
    if (index < 0 || index >= s.questions.length) return;
    state = state.copyWith(currentIndex: index);
  }

  Future<void> submit() async {
    final session = state.session;
    if (session == null || state.phase == QuizSessionPhase.submitting) return;

    state = state.copyWith(
      phase: QuizSessionPhase.submitting,
      clearError: true,
    );

    final answers = <QuestionAnswer>[
      for (final q in session.questions)
        QuestionAnswer(
          questionId: q.questionId,
          selectedAnswer: state.answers[q.questionId] ?? -1,
        ),
    ];
    final elapsed = state.startTime != null
        ? DateTime.now().difference(state.startTime!).inSeconds
        : null;

    try {
      developer.log(
        'quiz/submit setId=$_setId session=${session.quizSessionId} answers=${answers.length}',
        name: 'QuizSession',
      );
      final result = await _api.submitQuiz(
        setId: _setId,
        quizSessionId: session.quizSessionId,
        answers: answers,
        timeTakenSeconds: elapsed,
      );
      state = state.copyWith(
        phase: QuizSessionPhase.result,
        result: result,
      );
      if (!state.isRevision) {
        await _ref
            .read(activityControllerProvider.notifier)
            .recordQuizCompleted(
              setId: result.setId.isEmpty ? _setId : result.setId,
              setTitle: result.title,
              scorePercent: result.percentage.round(),
            );
      }
    } on ApiException catch (e) {
      developer.log('quiz/submit failed: ${e.message}', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.playing,
        error: e.message,
      );
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('quiz/submit failed: $msg', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.playing,
        error: msg,
      );
    }
  }

  /// Begin a revision session using the wrong question ids from the most
  /// recent submission.
  Future<void> startRevision() async {
    final result = state.result;
    if (result == null || result.wrongQuestionIds.isEmpty) return;

    state = const QuizSessionState(phase: QuizSessionPhase.loading);
    try {
      developer.log(
        'quiz/revision setId=$_setId wrong=${result.wrongQuestionIds.length}',
        name: 'QuizSession',
      );
      final session = await _api.startRevision(
        setId: _setId,
        originalQuizSessionId: result.quizSessionId,
        wrongQuestionIds: result.wrongQuestionIds,
      );
      _bootSession(session, isRevision: true);
    } on ApiException catch (e) {
      developer.log('quiz/revision failed: ${e.message}', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.failed,
        error: e.message,
      );
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('quiz/revision failed: $msg', name: 'QuizSession');
      state = state.copyWith(
        phase: QuizSessionPhase.failed,
        error: msg,
      );
    }
  }

  Future<void> retryStart() => start();
}

/// Per-set autoDispose family — disposes when the user leaves the page.
final quizSessionControllerProvider = StateNotifierProvider.autoDispose
    .family<QuizSessionController, QuizSessionState, String>((ref, setId) {
  return QuizSessionController(ref, setId);
});
