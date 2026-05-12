import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/services/activity_log.dart';
import '../data/flashcard_models.dart';
import 'flashcards_providers.dart';

/// Lifecycle phases of the deck-review screen.
enum DeckReviewPhase {
  loading,
  reviewing,
  finished,
  failed,
  empty,
}

class DeckReviewState {
  const DeckReviewState({
    this.phase = DeckReviewPhase.loading,
    this.cards = const [],
    this.currentIndex = 0,
    this.flipped = false,
    this.knownIds = const {},
    this.againIds = const {},
    this.shuffled = false,
    this.error,
  });

  final DeckReviewPhase phase;
  final List<DeckCard> cards;
  final int currentIndex;

  /// Whether the *current* card is showing its back.
  final bool flipped;

  /// Cards the user has tagged "I know it".
  final Set<String> knownIds;

  /// Cards the user has tagged "Show again".
  final Set<String> againIds;

  /// Whether the cards are currently shuffled (purely cosmetic flag).
  final bool shuffled;

  final String? error;

  DeckCard? get currentCard {
    if (cards.isEmpty) return null;
    final i = currentIndex.clamp(0, cards.length - 1);
    return cards[i];
  }

  int get total => cards.length;
  int get reviewed => knownIds.length + againIds.length;
  bool get isLast => currentIndex >= cards.length - 1;
  bool get isFirst => currentIndex <= 0;

  DeckReviewState copyWith({
    DeckReviewPhase? phase,
    List<DeckCard>? cards,
    int? currentIndex,
    bool? flipped,
    Set<String>? knownIds,
    Set<String>? againIds,
    bool? shuffled,
    String? error,
    bool clearError = false,
  }) {
    return DeckReviewState(
      phase: phase ?? this.phase,
      cards: cards ?? this.cards,
      currentIndex: currentIndex ?? this.currentIndex,
      flipped: flipped ?? this.flipped,
      knownIds: knownIds ?? this.knownIds,
      againIds: againIds ?? this.againIds,
      shuffled: shuffled ?? this.shuffled,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Owns the runtime state for a single flashcard review screen.
///
/// Loads the cards via `GET /flashcards/cards?deck_id=<uuid>` and exposes a
/// minimal "next/previous/flip + mark known/again" API for the UI.
class DeckReviewController extends StateNotifier<DeckReviewState> {
  DeckReviewController(this._ref, this._deckId)
      : super(const DeckReviewState()) {
    load();
  }

  final Ref _ref;
  final String _deckId;

  Future<void> load() async {
    state = const DeckReviewState(phase: DeckReviewPhase.loading);
    try {
      developer.log('flashcards/list deckId=$_deckId', name: 'DeckReview');
      final api = _ref.read(flashcardsApiProvider);
      final cards = await api.listCardsForDeck(_deckId);
      if (cards.isEmpty) {
        state = const DeckReviewState(phase: DeckReviewPhase.empty);
        return;
      }
      state = DeckReviewState(
        phase: DeckReviewPhase.reviewing,
        cards: cards,
      );
    } on ApiException catch (e) {
      developer.log('flashcards/list failed: ${e.message}', name: 'DeckReview');
      state = state.copyWith(
        phase: DeckReviewPhase.failed,
        error: e.message,
      );
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('flashcards/list failed: $msg', name: 'DeckReview');
      state = state.copyWith(
        phase: DeckReviewPhase.failed,
        error: msg,
      );
    }
  }

  void flip() {
    if (state.phase != DeckReviewPhase.reviewing) return;
    state = state.copyWith(flipped: !state.flipped);
  }

  void next() {
    if (state.phase != DeckReviewPhase.reviewing) return;
    if (state.isLast) {
      state = state.copyWith(phase: DeckReviewPhase.finished);
      return;
    }
    state = state.copyWith(
      currentIndex: state.currentIndex + 1,
      flipped: false,
    );
  }

  void previous() {
    if (state.phase != DeckReviewPhase.reviewing) return;
    if (state.isFirst) return;
    state = state.copyWith(
      currentIndex: state.currentIndex - 1,
      flipped: false,
    );
  }

  void markKnown() {
    final c = state.currentCard;
    if (c == null) return;
    final next = {...state.knownIds, c.cardId};
    final stillAgain = {...state.againIds}..remove(c.cardId);
    final wasMarked =
        state.knownIds.contains(c.cardId) || state.againIds.contains(c.cardId);
    state = state.copyWith(knownIds: next, againIds: stillAgain);
    if (!wasMarked) _bumpCardsReviewedStat();
    _advance();
  }

  void markAgain() {
    final c = state.currentCard;
    if (c == null) return;
    final next = {...state.againIds, c.cardId};
    final stillKnown = {...state.knownIds}..remove(c.cardId);
    final wasMarked =
        state.knownIds.contains(c.cardId) || state.againIds.contains(c.cardId);
    state = state.copyWith(againIds: next, knownIds: stillKnown);
    if (!wasMarked) _bumpCardsReviewedStat();
    _advance();
  }

  void _bumpCardsReviewedStat() {
    // Fire-and-forget — the activity log writes asynchronously to
    // SharedPreferences. We don't await to avoid blocking the UI.
    _ref.read(activityControllerProvider.notifier).recordCardReviewed();
  }

  void _advance() {
    if (state.isLast) {
      state = state.copyWith(phase: DeckReviewPhase.finished, flipped: false);
    } else {
      state = state.copyWith(
        currentIndex: state.currentIndex + 1,
        flipped: false,
      );
    }
  }

  void shuffle() {
    if (state.cards.length < 2) return;
    final shuffled = [...state.cards]..shuffle(math.Random());
    state = state.copyWith(
      cards: shuffled,
      currentIndex: 0,
      flipped: false,
      shuffled: true,
      phase: DeckReviewPhase.reviewing,
    );
  }

  /// Restart the deck from card 0 (used by the "Review again" action on
  /// the finished screen). Cleared status preserves shuffle state.
  void restart({bool resetMarks = true}) {
    state = state.copyWith(
      phase: DeckReviewPhase.reviewing,
      currentIndex: 0,
      flipped: false,
      knownIds: resetMarks ? const {} : state.knownIds,
      againIds: resetMarks ? const {} : state.againIds,
    );
  }

  /// Restart but only with the cards the user marked "Again".
  void restartAgainOnly() {
    final remaining = [
      for (final c in state.cards)
        if (state.againIds.contains(c.cardId)) c,
    ];
    if (remaining.isEmpty) {
      state = state.copyWith(phase: DeckReviewPhase.finished);
      return;
    }
    state = DeckReviewState(
      phase: DeckReviewPhase.reviewing,
      cards: remaining,
      shuffled: state.shuffled,
    );
  }
}

/// Per-deck autoDispose family — disposes when the user leaves the page.
final deckReviewControllerProvider = StateNotifierProvider.autoDispose
    .family<DeckReviewController, DeckReviewState, String>((ref, deckId) {
  return DeckReviewController(ref, deckId);
});
