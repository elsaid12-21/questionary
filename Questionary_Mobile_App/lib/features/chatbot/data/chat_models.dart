/// Author of a single chat bubble.
enum ChatRole { user, assistant }

/// One message in the local conversation log. The backend is stateless
/// per-request (it identifies sessions by `session_id`), so we keep the
/// rendered transcript on the client.
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
    this.sources = const [],
  });

  final ChatRole role;
  final String content;
  final DateTime timestamp;

  /// Source filenames returned by the backend for the assistant turn.
  final List<String> sources;

  bool get isUser => role == ChatRole.user;
}

/// Response from `POST /chat`.
class ChatResponseDto {
  const ChatResponseDto({
    required this.response,
    required this.sessionId,
    required this.sources,
  });

  factory ChatResponseDto.fromJson(Map<String, dynamic> json) {
    return ChatResponseDto(
      response: (json['response'] as String?) ?? '',
      sessionId: (json['session_id'] as String?) ?? '',
      sources: [
        for (final raw in (json['sources'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
    );
  }

  final String response;
  final String sessionId;
  final List<String> sources;
}
