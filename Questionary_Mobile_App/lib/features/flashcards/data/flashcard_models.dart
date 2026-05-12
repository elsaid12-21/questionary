/// One row in `GET /flashcards/decks` (DeckOut).
class DeckSummary {
  const DeckSummary({
    required this.deckId,
    required this.title,
    required this.description,
    required this.tags,
    required this.language,
    required this.createdAt,
  });

  factory DeckSummary.fromJson(Map<String, dynamic> json) {
    final created = json['created_at'];
    return DeckSummary(
      deckId: (json['deck_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Untitled deck',
      description: json['description'] as String?,
      tags: [
        for (final t in (json['tags'] as List? ?? const []))
          t?.toString() ?? '',
      ],
      language: json['language'] as String?,
      createdAt: created is String
          ? DateTime.tryParse(created)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
    );
  }

  final String deckId;
  final String title;
  final String? description;
  final List<String> tags;
  final String? language;
  final DateTime createdAt;
}

/// One generated card in the response from `POST /agents/flashcards`.
class GeneratedCard {
  const GeneratedCard({
    required this.front,
    required this.back,
    required this.sourceFile,
  });

  factory GeneratedCard.fromJson(Map<String, dynamic> json) {
    return GeneratedCard(
      front: (json['front'] as String?) ?? '',
      back: (json['back'] as String?) ?? '',
      sourceFile: (json['source_file'] as String?) ?? '',
    );
  }

  final String front;
  final String back;
  final String sourceFile;
}

/// Full response shape from `POST /agents/flashcards`.
class GeneratedDeck {
  const GeneratedDeck({
    required this.deckId,
    required this.deckTitle,
    required this.cardsCreated,
    required this.cards,
    required this.sourceFiles,
  });

  factory GeneratedDeck.fromJson(Map<String, dynamic> json) {
    return GeneratedDeck(
      deckId: (json['deck_id'] as Object?)?.toString() ?? '',
      deckTitle: (json['deck_title'] as String?) ?? 'Untitled deck',
      cardsCreated: (json['cards_created'] as num?)?.toInt() ?? 0,
      cards: [
        for (final raw in (json['cards'] as List? ?? const []))
          if (raw is Map)
            GeneratedCard.fromJson(Map<String, dynamic>.from(raw)),
      ],
      sourceFiles: [
        for (final raw in (json['source_files'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
    );
  }

  final String deckId;
  final String deckTitle;
  final int cardsCreated;
  final List<GeneratedCard> cards;
  final List<String> sourceFiles;
}

/// One row in `GET /flashcards/cards?deck_id=...` (`CardOut`).
///
/// The backend wraps the card body inside a nested `content` object with
/// `front`, `back`, optional `cloze` and `hints`. We flatten the most
/// useful fields here for the review screen.
class DeckCard {
  const DeckCard({
    required this.cardId,
    required this.deckId,
    required this.front,
    required this.back,
    required this.hints,
    required this.cloze,
    required this.createdAt,
  });

  factory DeckCard.fromJson(Map<String, dynamic> json) {
    final content = json['content'];
    final contentMap = content is Map
        ? Map<String, dynamic>.from(content)
        : <String, dynamic>{};
    final created = json['created_at'];
    return DeckCard(
      cardId: (json['card_id'] as Object?)?.toString() ?? '',
      deckId: (json['deck_id'] as Object?)?.toString() ?? '',
      front: (contentMap['front'] as String?) ?? '',
      back: (contentMap['back'] as String?) ?? '',
      hints: [
        for (final h in (contentMap['hints'] as List? ?? const []))
          h?.toString() ?? '',
      ],
      cloze: [
        for (final c in (contentMap['cloze'] as List? ?? const []))
          c?.toString() ?? '',
      ],
      createdAt: created is String
          ? DateTime.tryParse(created)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
    );
  }

  final String cardId;
  final String deckId;
  final String front;
  final String back;
  final List<String> hints;
  final List<String> cloze;
  final DateTime createdAt;

  bool get hasBack => back.trim().isNotEmpty;
}
