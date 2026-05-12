import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/activity_log.dart';
import '../data/summaries_api.dart';
import '../data/summary_models.dart';

final summariesApiProvider = Provider<SummariesApi>((ref) {
  return SummariesApi(ref.watch(dioProvider));
});

class SummariesListState {
  const SummariesListState({
    this.summaries = const [],
    this.isLoading = false,
    this.error,
    this.deletingIds = const <String>{},
  });

  final List<SummaryItem> summaries;
  final bool isLoading;
  final String? error;

  /// Summary IDs currently being deleted on the server. The UI dims those
  /// rows and disables their menu while in flight.
  final Set<String> deletingIds;

  bool isDeleting(String summaryId) => deletingIds.contains(summaryId);

  SummariesListState copyWith({
    List<SummaryItem>? summaries,
    bool? isLoading,
    String? error,
    Set<String>? deletingIds,
    bool clearError = false,
  }) {
    return SummariesListState(
      summaries: summaries ?? this.summaries,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      deletingIds: deletingIds ?? this.deletingIds,
    );
  }
}

class SummariesListController extends StateNotifier<SummariesListState> {
  SummariesListController(this._ref) : super(const SummariesListState()) {
    refresh();
  }

  final Ref _ref;

  SummariesApi get _api => _ref.read(summariesApiProvider);

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _api.listSummaries();
      state = state.copyWith(
        summaries: res.summaries,
        isLoading: false,
      );
    } on ApiException catch (e) {
      developer.log('summaries/list failed: ${e.message}', name: 'Summaries');
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('summaries/list failed: $msg', name: 'Summaries');
      state = state.copyWith(
        isLoading: false,
        error: msg,
      );
    }
  }

  void prependGenerated(GeneratedSummary generated) {
    state = state.copyWith(
      summaries: [generated.toSummaryItem(), ...state.summaries],
    );
  }

  /// Deletes a summary on the backend and removes it from the local list.
  /// Returns `true` on success; on failure `state.error` is populated so
  /// the UI can surface it via snackbar.
  Future<bool> deleteSummary(SummaryItem summary) async {
    if (state.deletingIds.contains(summary.summaryId)) return false;
    state = state.copyWith(
      deletingIds: {...state.deletingIds, summary.summaryId},
      clearError: true,
    );
    try {
      developer.log('summaries/delete id=${summary.summaryId}',
          name: 'Summaries');
      await _api.deleteSummary(summary.summaryId);
      final remainingDeleting = {...state.deletingIds}
        ..remove(summary.summaryId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        summaries: state.summaries
            .where((s) => s.summaryId != summary.summaryId)
            .toList(growable: false),
      );
      await _ref
          .read(activityControllerProvider.notifier)
          .recordSummaryDeleted(
            summaryId: summary.summaryId,
            title: summary.title,
          );
      return true;
    } on ApiException catch (e) {
      developer.log('summaries/delete failed: ${e.message}', name: 'Summaries');
      final remainingDeleting = {...state.deletingIds}
        ..remove(summary.summaryId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        error: e.message,
      );
      return false;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('summaries/delete failed: $msg', name: 'Summaries');
      final remainingDeleting = {...state.deletingIds}
        ..remove(summary.summaryId);
      state = state.copyWith(
        deletingIds: remainingDeleting,
        error: msg,
      );
      return false;
    }
  }
}

final summariesListControllerProvider =
    StateNotifierProvider<SummariesListController, SummariesListState>((ref) {
  return SummariesListController(ref);
});

class SummaryGenerationState {
  const SummaryGenerationState({
    this.isGenerating = false,
    this.error,
    this.generated,
  });

  final bool isGenerating;
  final String? error;
  final GeneratedSummary? generated;

  SummaryGenerationState copyWith({
    bool? isGenerating,
    String? error,
    GeneratedSummary? generated,
    bool clearError = false,
    bool clearGenerated = false,
  }) {
    return SummaryGenerationState(
      isGenerating: isGenerating ?? this.isGenerating,
      error: clearError ? null : (error ?? this.error),
      generated: clearGenerated ? null : (generated ?? this.generated),
    );
  }
}

class SummaryGenerationController
    extends StateNotifier<SummaryGenerationState> {
  SummaryGenerationController(this._ref)
      : super(const SummaryGenerationState());

  final Ref _ref;

  Future<GeneratedSummary?> generate({
    required List<({String filename, List<int> bytes})> files,
    required String title,
    required String summaryLength,
  }) async {
    state = const SummaryGenerationState(isGenerating: true);
    try {
      final api = _ref.read(summariesApiProvider);
      final result = await api.generateSummary(
        files: files,
        title: title,
        summaryLength: summaryLength,
      );
      state = SummaryGenerationState(generated: result);
      _ref
          .read(summariesListControllerProvider.notifier)
          .prependGenerated(result);
      await _ref
          .read(activityControllerProvider.notifier)
          .recordSummaryGenerated(
            summaryId: result.summaryId,
            title: result.title,
          );
      return result;
    } on ApiException catch (e) {
      developer.log(
        'summaries/generate failed: ${e.message}',
        name: 'Summaries',
      );
      state = SummaryGenerationState(error: e.message);
      return null;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('summaries/generate failed: $msg', name: 'Summaries');
      state = SummaryGenerationState(error: msg);
      return null;
    }
  }

  void reset() => state = const SummaryGenerationState();
}

final summaryGenerationControllerProvider = StateNotifierProvider.autoDispose<
    SummaryGenerationController, SummaryGenerationState>((ref) {
  return SummaryGenerationController(ref);
});

class SummaryDetailState {
  const SummaryDetailState({
    this.summary,
    this.isLoading = false,
    this.error,
  });

  final SummaryItem? summary;
  final bool isLoading;
  final String? error;

  SummaryDetailState copyWith({
    SummaryItem? summary,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return SummaryDetailState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SummaryDetailController extends StateNotifier<SummaryDetailState> {
  SummaryDetailController(this._ref, this._summaryId)
      : super(const SummaryDetailState(isLoading: true)) {
    load();
  }

  final Ref _ref;
  final String _summaryId;

  SummariesApi get _api => _ref.read(summariesApiProvider);

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final summary = await _api.getSummary(_summaryId);
      state = state.copyWith(summary: summary, isLoading: false);
      await _ref
          .read(activityControllerProvider.notifier)
          .recordSummaryOpened(
            summaryId: summary.summaryId,
            title: summary.title,
          );
    } on ApiException catch (e) {
      developer.log(
        'summaries/detail failed: id=$_summaryId error=${e.message}',
        name: 'Summaries',
      );
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log(
        'summaries/detail failed: id=$_summaryId error=$msg',
        name: 'Summaries',
      );
      state = state.copyWith(isLoading: false, error: msg);
    }
  }
}

final summaryDetailControllerProvider = StateNotifierProvider.autoDispose
    .family<SummaryDetailController, SummaryDetailState, String>(
        (ref, summaryId) {
  return SummaryDetailController(ref, summaryId);
});
