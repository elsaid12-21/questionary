import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/activity_log.dart';
import '../data/quiz_api.dart';
import '../data/quiz_models.dart';

final quizApiProvider = Provider<QuizApi>((ref) {
  return QuizApi(ref.watch(dioProvider));
});

class QuizListState {
  const QuizListState({
    this.sets = const [],
    this.isLoading = false,
    this.error,
    this.deletingIds = const {},
  });

  final List<QuestionSetSummary> sets;
  final bool isLoading;
  final String? error;

  /// Set IDs currently being deleted on the server. The UI dims those
  /// rows and disables the menu button while in flight.
  final Set<String> deletingIds;

  bool isDeleting(String setId) => deletingIds.contains(setId);

  QuizListState copyWith({
    List<QuestionSetSummary>? sets,
    bool? isLoading,
    String? error,
    Set<String>? deletingIds,
    bool clearError = false,
  }) {
    return QuizListState(
      sets: sets ?? this.sets,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      deletingIds: deletingIds ?? this.deletingIds,
    );
  }
}

class QuizListController extends StateNotifier<QuizListState> {
  QuizListController(this._ref) : super(const QuizListState()) {
    refresh();
  }

  final Ref _ref;

  QuizApi get _api => _ref.read(quizApiProvider);

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final sets = await _api.listQuestionSets();
      state = state.copyWith(sets: sets, isLoading: false);
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ApiException.from(e).message,
      );
    }
  }

  /// Deletes the set on the server and removes it from the local list.
  /// Returns `true` on success; on failure the error message is set on
  /// state so the UI can surface it via snackbar.
  Future<bool> deleteSet(QuestionSetSummary set) async {
    if (state.deletingIds.contains(set.setId)) return false;
    state = state.copyWith(
      deletingIds: {...state.deletingIds, set.setId},
      clearError: true,
    );
    try {
      developer.log('question-sets/delete setId=${set.setId}',
          name: 'QuizList');
      await _api.deleteQuestionSet(set.setId);
      final remainingDeleting = {...state.deletingIds}..remove(set.setId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        sets: state.sets
            .where((s) => s.setId != set.setId)
            .toList(growable: false),
      );
      await _ref
          .read(activityControllerProvider.notifier)
          .recordQuizDeleted(setId: set.setId, setTitle: set.title);
      return true;
    } on ApiException catch (e) {
      developer.log('question-sets/delete failed: ${e.message}',
          name: 'QuizList');
      final remainingDeleting = {...state.deletingIds}..remove(set.setId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        error: e.message,
      );
      return false;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('question-sets/delete failed: $msg', name: 'QuizList');
      final remainingDeleting = {...state.deletingIds}..remove(set.setId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        error: msg,
      );
      return false;
    }
  }

  /// Insert a freshly generated set at the top of the local list, so the UI
  /// reflects the create immediately without a round-trip.
  void prependGenerated(GeneratedMcqSet generated) {
    state = state.copyWith(
      sets: [
        QuestionSetSummary(
          setId: generated.setId,
          title: generated.setTitle,
          description: null,
          questionsCount: generated.questionsCreated,
          createdAt: DateTime.now(),
        ),
        ...state.sets,
      ],
    );
  }
}

final quizListControllerProvider =
    StateNotifierProvider<QuizListController, QuizListState>((ref) {
  return QuizListController(ref);
});

/// State for the AI generation sheet on the Quiz tab.
class QuizGenerationState {
  const QuizGenerationState({
    this.isGenerating = false,
    this.error,
    this.generated,
  });

  final bool isGenerating;
  final String? error;
  final GeneratedMcqSet? generated;

  QuizGenerationState copyWith({
    bool? isGenerating,
    String? error,
    GeneratedMcqSet? generated,
    bool clearError = false,
    bool clearGenerated = false,
  }) {
    return QuizGenerationState(
      isGenerating: isGenerating ?? this.isGenerating,
      error: clearError ? null : (error ?? this.error),
      generated: clearGenerated ? null : (generated ?? this.generated),
    );
  }
}

class QuizGenerationController extends StateNotifier<QuizGenerationState> {
  QuizGenerationController(this._ref) : super(const QuizGenerationState());

  final Ref _ref;

  Future<GeneratedMcqSet?> generate({
    required List<({String filename, List<int> bytes})> files,
    required int numQuestions,
    required String setTitle,
    String? setDescription,
  }) async {
    state = const QuizGenerationState(isGenerating: true);
    try {
      final api = _ref.read(quizApiProvider);
      final result = await api.generateMcq(
        files: files,
        numQuestions: numQuestions,
        setTitle: setTitle,
        setDescription: setDescription,
      );
      state = QuizGenerationState(generated: result);
      _ref.read(quizListControllerProvider.notifier).prependGenerated(result);
      await _ref
          .read(activityControllerProvider.notifier)
          .recordQuizGenerated(
            setId: result.setId,
            setTitle: result.setTitle,
            questionsCreated: result.questionsCreated,
          );
      return result;
    } on ApiException catch (e) {
      state = QuizGenerationState(error: e.message);
      return null;
    } catch (e) {
      state = QuizGenerationState(error: ApiException.from(e).message);
      return null;
    }
  }

  void reset() => state = const QuizGenerationState();
}

final quizGenerationControllerProvider = StateNotifierProvider.autoDispose<
    QuizGenerationController, QuizGenerationState>((ref) {
  return QuizGenerationController(ref);
});
