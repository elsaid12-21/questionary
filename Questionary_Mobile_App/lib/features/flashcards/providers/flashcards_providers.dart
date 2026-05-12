import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/activity_log.dart';
import '../data/flashcard_models.dart';
import '../data/flashcards_api.dart';

final flashcardsApiProvider = Provider<FlashcardsApi>((ref) {
  return FlashcardsApi(ref.watch(dioProvider));
});

class FlashcardsListState {
  const FlashcardsListState({
    this.decks = const [],
    this.isLoading = false,
    this.error,
    this.deletingIds = const {},
  });

  final List<DeckSummary> decks;
  final bool isLoading;
  final String? error;

  /// Deck ids currently being deleted (the UI dims those rows).
  final Set<String> deletingIds;

  bool isDeleting(String deckId) => deletingIds.contains(deckId);

  FlashcardsListState copyWith({
    List<DeckSummary>? decks,
    bool? isLoading,
    String? error,
    Set<String>? deletingIds,
    bool clearError = false,
  }) {
    return FlashcardsListState(
      decks: decks ?? this.decks,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      deletingIds: deletingIds ?? this.deletingIds,
    );
  }
}

class FlashcardsListController extends StateNotifier<FlashcardsListState> {
  FlashcardsListController(this._ref) : super(const FlashcardsListState()) {
    refresh();
  }

  final Ref _ref;

  FlashcardsApi get _api => _ref.read(flashcardsApiProvider);

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final decks = await _api.listDecks();
      state = state.copyWith(decks: decks, isLoading: false);
    } on ApiException catch (e) {
      developer.log('flashcards/list failed: ${e.message}', name: 'Flashcards');
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('flashcards/list failed: $msg', name: 'Flashcards');
      state = state.copyWith(
        isLoading: false,
        error: msg,
      );
    }
  }

  void prependGenerated(GeneratedDeck generated) {
    state = state.copyWith(
      decks: [
        DeckSummary(
          deckId: generated.deckId,
          title: generated.deckTitle,
          description: null,
          tags: const [],
          language: null,
          createdAt: DateTime.now(),
        ),
        ...state.decks,
      ],
    );
  }

  /// Deletes a deck and removes it from the list on success. Returns
  /// `true` on success; `false` (with `state.error` populated) on failure.
  Future<bool> deleteDeck(DeckSummary deck) async {
    if (state.deletingIds.contains(deck.deckId)) return false;
    state = state.copyWith(
      deletingIds: {...state.deletingIds, deck.deckId},
      clearError: true,
    );
    try {
      developer.log('flashcards/delete deckId=${deck.deckId}',
          name: 'Flashcards');
      await _api.deleteDeck(deck.deckId);
      final next = {...state.deletingIds}..remove(deck.deckId);
      state = state.copyWith(
        deletingIds: next,
        decks: state.decks
            .where((d) => d.deckId != deck.deckId)
            .toList(growable: false),
      );
      await _ref.read(activityControllerProvider.notifier).recordDeckDeleted(
            deckId: deck.deckId,
            deckTitle: deck.title,
          );
      return true;
    } on ApiException catch (e) {
      developer.log('flashcards/delete failed: ${e.message}',
          name: 'Flashcards');
      final next = {...state.deletingIds}..remove(deck.deckId);
      state = state.copyWith(deletingIds: next, error: e.message);
      return false;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('flashcards/delete failed: $msg', name: 'Flashcards');
      final next = {...state.deletingIds}..remove(deck.deckId);
      state = state.copyWith(deletingIds: next, error: msg);
      return false;
    }
  }
}

final flashcardsListControllerProvider =
    StateNotifierProvider<FlashcardsListController, FlashcardsListState>((ref) {
  return FlashcardsListController(ref);
});

class FlashcardGenerationState {
  const FlashcardGenerationState({
    this.isGenerating = false,
    this.error,
    this.generated,
  });

  final bool isGenerating;
  final String? error;
  final GeneratedDeck? generated;

  FlashcardGenerationState copyWith({
    bool? isGenerating,
    String? error,
    GeneratedDeck? generated,
    bool clearError = false,
    bool clearGenerated = false,
  }) {
    return FlashcardGenerationState(
      isGenerating: isGenerating ?? this.isGenerating,
      error: clearError ? null : (error ?? this.error),
      generated: clearGenerated ? null : (generated ?? this.generated),
    );
  }
}

class FlashcardGenerationController
    extends StateNotifier<FlashcardGenerationState> {
  FlashcardGenerationController(this._ref)
      : super(const FlashcardGenerationState());

  final Ref _ref;

  Future<GeneratedDeck?> generate({
    required List<({String filename, List<int> bytes})> files,
    required int numCards,
    required String deckTitle,
    String? deckDescription,
  }) async {
    state = const FlashcardGenerationState(isGenerating: true);
    try {
      final api = _ref.read(flashcardsApiProvider);
      final result = await api.generateDeck(
        files: files,
        numCards: numCards,
        deckTitle: deckTitle,
        deckDescription: deckDescription,
      );
      state = FlashcardGenerationState(generated: result);
      _ref
          .read(flashcardsListControllerProvider.notifier)
          .prependGenerated(result);
      await _ref.read(activityControllerProvider.notifier).recordDeckGenerated(
            deckId: result.deckId,
            deckTitle: result.deckTitle,
            cardsCreated: result.cardsCreated,
          );
      return result;
    } on ApiException catch (e) {
      state = FlashcardGenerationState(error: e.message);
      return null;
    } catch (e) {
      state = FlashcardGenerationState(error: ApiException.from(e).message);
      return null;
    }
  }

  void reset() => state = const FlashcardGenerationState();
}

final flashcardGenerationControllerProvider = StateNotifierProvider.autoDispose<
    FlashcardGenerationController, FlashcardGenerationState>((ref) {
  return FlashcardGenerationController(ref);
});
