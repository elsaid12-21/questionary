/// One row in `GET /summaries`.
class SummaryItem {
  const SummaryItem({
    required this.summaryId,
    required this.title,
    required this.content,
    required this.keyPoints,
    required this.sourceFiles,
    required this.wordCount,
    required this.createdAt,
  });

  factory SummaryItem.fromJson(Map<String, dynamic> json) {
    final created = json['created_at'];
    return SummaryItem(
      summaryId: (json['summary_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Untitled summary',
      content: (json['content'] as String?) ?? '',
      keyPoints: [
        for (final raw in (json['key_points'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      sourceFiles: [
        for (final raw in (json['source_files'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      createdAt: created is String
          ? DateTime.tryParse(created)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
    );
  }

  final String summaryId;
  final String title;
  final String content;
  final List<String> keyPoints;
  final List<String> sourceFiles;
  final int wordCount;
  final DateTime createdAt;

  /// Approximate read time in minutes (assumes 220 wpm).
  int get readTimeMinutes {
    if (wordCount <= 0) return 1;
    return (wordCount / 220).ceil().clamp(1, 60);
  }

  /// First non-empty paragraph of the summary, suitable as a list snippet.
  String get snippet {
    if (content.trim().isEmpty) return '';
    return content.trim().split(RegExp(r'\n\s*\n')).first.trim();
  }
}

/// Response wrapper for `GET /summaries`.
class SummaryListResponse {
  const SummaryListResponse({required this.summaries, required this.total});

  factory SummaryListResponse.fromJson(Map<String, dynamic> json) {
    final raw = (json['summaries'] as List?) ?? const [];
    return SummaryListResponse(
      summaries: [
        for (final item in raw)
          if (item is Map) SummaryItem.fromJson(Map<String, dynamic>.from(item)),
      ],
      total: (json['total'] as num?)?.toInt() ?? raw.length,
    );
  }

  final List<SummaryItem> summaries;
  final int total;
}

/// Response from `POST /agents/summary` (mirrors `SummaryGenerationResponseOut`).
class GeneratedSummary {
  const GeneratedSummary({
    required this.summaryId,
    required this.title,
    required this.content,
    required this.keyPoints,
    required this.sourceFiles,
    required this.wordCount,
  });

  factory GeneratedSummary.fromJson(Map<String, dynamic> json) {
    return GeneratedSummary(
      summaryId: (json['summary_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      keyPoints: [
        for (final raw in (json['key_points'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      sourceFiles: [
        for (final raw in (json['source_files'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
    );
  }

  final String summaryId;
  final String title;
  final String content;
  final List<String> keyPoints;
  final List<String> sourceFiles;
  final int wordCount;

  SummaryItem toSummaryItem() => SummaryItem(
        summaryId: summaryId,
        title: title,
        content: content,
        keyPoints: keyPoints,
        sourceFiles: sourceFiles,
        wordCount: wordCount,
        createdAt: DateTime.now(),
      );
}
