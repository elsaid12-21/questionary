import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../data/chat_models.dart';
import '../data/chatbot_api.dart';

final chatbotApiProvider = Provider<ChatbotApi>((ref) {
  return ChatbotApi(ref.watch(dioProvider));
});

class ChatState {
  const ChatState({
    this.messages = const [],
    this.sessionId,
    this.isSending = false,
    this.error,
  });

  final List<ChatMessage> messages;
  final String? sessionId;
  final bool isSending;
  final String? error;

  ChatState copyWith({
    List<ChatMessage>? messages,
    String? sessionId,
    bool? isSending,
    String? error,
    bool clearError = false,
    bool clearSession = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sessionId: clearSession ? null : (sessionId ?? this.sessionId),
      isSending: isSending ?? this.isSending,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ChatController extends StateNotifier<ChatState> {
  ChatController(this._api) : super(const ChatState());

  final ChatbotApi _api;

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isSending) return;

    final userMsg = ChatMessage(
      role: ChatRole.user,
      content: trimmed,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
      clearError: true,
    );

    try {
      final res = await _api.sendMessage(
        message: trimmed,
        sessionId: state.sessionId,
      );
      final assistantMsg = ChatMessage(
        role: ChatRole.assistant,
        content: res.response,
        timestamp: DateTime.now(),
        sources: res.sources,
      );
      state = state.copyWith(
        messages: [...state.messages, assistantMsg],
        sessionId: res.sessionId.isNotEmpty ? res.sessionId : state.sessionId,
        isSending: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isSending: false, error: e.message);
    } catch (e) {
      state = state.copyWith(
        isSending: false,
        error: ApiException.from(e).message,
      );
    }
  }

  Future<void> reset() async {
    final id = state.sessionId;
    state = const ChatState();
    if (id != null && id.isNotEmpty) {
      try {
        await _api.clearSession(id);
      } catch (_) {
        // Best-effort. If the backend doesn't know the session anymore
        // (e.g. server restart) we just continue with a fresh local state.
      }
    }
  }
}

final chatControllerProvider =
    StateNotifierProvider<ChatController, ChatState>((ref) {
  return ChatController(ref.watch(chatbotApiProvider));
});
