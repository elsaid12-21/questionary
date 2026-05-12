import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'chat_models.dart';

class ChatbotApi {
  ChatbotApi(this._dio);

  final Dio _dio;

  /// `POST /chat` — sends a user message. Pass the previous `sessionId` to
  /// continue a conversation; pass `null` to start a fresh one.
  Future<ChatResponseDto> sendMessage({
    required String message,
    String? sessionId,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/chat',
        data: {
          'message': message,
          if (sessionId != null) 'session_id': sessionId,
        },
        options: Options(
          // Chat answers can take 10–20s with RAG; bump the read timeout.
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
      return ChatResponseDto.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `DELETE /chat/session/{session_id}`.
  Future<void> clearSession(String sessionId) async {
    try {
      await _dio.delete<dynamic>('/chat/session/$sessionId');
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
