import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'flashcard_models.dart';

class FlashcardsApi {
  FlashcardsApi(this._dio);

  final Dio _dio;

  /// `GET /flashcards/decks` — returns the user's decks.
  Future<List<DeckSummary>> listDecks() async {
    try {
      final res = await _dio.get<List<dynamic>>('/flashcards/decks');
      return [
        for (final raw in res.data ?? const [])
          if (raw is Map) DeckSummary.fromJson(Map<String, dynamic>.from(raw)),
      ];
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `GET /flashcards/cards?deck_id=<uuid>` — returns the cards for one deck.
  ///
  /// The backend filters the query when `deck_id` is provided; without it
  /// every card the user owns is returned.
  Future<List<DeckCard>> listCardsForDeck(String deckId) async {
    try {
      final res = await _dio.get<List<dynamic>>(
        '/flashcards/cards',
        queryParameters: {'deck_id': deckId},
      );
      return [
        for (final raw in res.data ?? const [])
          if (raw is Map) DeckCard.fromJson(Map<String, dynamic>.from(raw)),
      ];
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `DELETE /flashcards/decks/{deck_id}` — removes a deck and all its
  /// cards. Returns when the backend confirms.
  Future<void> deleteDeck(String deckId) async {
    try {
      await _dio.delete<dynamic>('/flashcards/decks/$deckId');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /agents/flashcards` — multipart upload of one or more PDFs
  /// plus deck metadata.
  Future<GeneratedDeck> generateDeck({
    required List<({String filename, List<int> bytes})> files,
    required int numCards,
    required String deckTitle,
    String? deckDescription,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final formMap = <String, dynamic>{
        'files': [
          for (final f in files)
            MultipartFile.fromBytes(
              f.bytes,
              filename: f.filename,
              contentType: DioMediaType('application', 'pdf'),
            ),
        ],
        'num_cards': numCards,
        'deck_title': deckTitle,
        if (deckDescription != null && deckDescription.isNotEmpty)
          'deck_description': deckDescription,
      };
      final res = await _dio.post<Map<String, dynamic>>(
        '/agents/flashcards',
        data: FormData.fromMap(formMap),
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 3),
        ),
        onSendProgress: onSendProgress,
      );
      return GeneratedDeck.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
