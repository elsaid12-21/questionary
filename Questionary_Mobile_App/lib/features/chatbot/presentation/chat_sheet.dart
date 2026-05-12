import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/gradient_text.dart';
import '../data/chat_models.dart';
import '../providers/chatbot_provider.dart';

/// Modal bottom sheet that hosts a real-time chat with `/chat`.
///
/// Open via `showModalBottomSheet` — this widget assumes it owns ~85% of the
/// viewport. Use `useSafeArea: true` and `isScrollControlled: true`.
class ChatSheet extends ConsumerStatefulWidget {
  const ChatSheet({super.key});

  @override
  ConsumerState<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends ConsumerState<ChatSheet> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputController.text;
    if (text.trim().isEmpty) return;
    _inputController.clear();
    await ref.read(chatControllerProvider.notifier).send(text);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider);

    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final viewportHeight = MediaQuery.of(context).size.height;

    // Auto-scroll on new messages.
    ref.listen(chatControllerProvider, (prev, next) {
      if ((prev?.messages.length ?? 0) != next.messages.length) {
        _scrollToBottom();
      }
    });

    return SizedBox(
      height: viewportHeight * 0.88,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDefault,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: AppColors.indigo300, size: 20),
                  const SizedBox(width: 8),
                  GradientText(
                    'Questionary AI',
                    style: AppTypography.titleLg,
                    gradient: AppColors.headlineGradient,
                  ),
                  const Spacer(),
                  if (state.messages.isNotEmpty)
                    IconButton(
                      tooltip: 'New conversation',
                      onPressed: state.isSending
                          ? null
                          : () => ref
                              .read(chatControllerProvider.notifier)
                              .reset(),
                      icon: const Icon(Icons.restart_alt_rounded,
                          color: AppColors.textMuted, size: 20),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: state.messages.isEmpty
                  ? const _EmptyChat()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      itemCount: state.messages.length +
                          (state.isSending ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i >= state.messages.length) {
                          return const _ThinkingBubble();
                        }
                        return _MessageBubble(message: state.messages[i]);
                      },
                    ),
            ),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: _InlineError(message: state.error!),
              ),
            _Composer(
              controller: _inputController,
              isSending: state.isSending,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    const suggestions = [
      'What did Lecture 5 say about race conditions?',
      'Summarize chapter 3 in three bullet points.',
      'Quiz me on the operating systems chapter.',
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        const SizedBox(height: 12),
        Text(
          'Ask anything about your uploaded PDFs.',
          style: AppTypography.bodyMd
              .copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        for (final s in suggestions) ...[
          _SuggestionChip(label: s),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _SuggestionChip extends ConsumerWidget {
  const _SuggestionChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => ref.read(chatControllerProvider.notifier).send(label),
      child: Row(
        children: [
          const Icon(Icons.bolt_rounded,
              color: AppColors.indigo300, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.textPrimary)),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 12, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) const _AssistantAvatar(),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.indigoAlpha15
                    : AppColors.whiteAlpha05,
                border: Border.all(
                  color: isUser
                      ? AppColors.indigoAlpha25
                      : AppColors.borderDefault,
                ),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    message.content,
                    style: AppTypography.bodyMd
                        .copyWith(color: AppColors.textPrimary),
                  ),
                  if (message.sources.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final src in message.sources)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.purpleAlpha10,
                              border:
                                  Border.all(color: AppColors.purpleAlpha20),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              src,
                              style: AppTypography.captionSm
                                  .copyWith(color: AppColors.purple300),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantAvatar extends StatelessWidget {
  const _AssistantAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.brandGradient,
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.auto_awesome_rounded,
          color: Colors.white, size: 16),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _AssistantAvatar(),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.whiteAlpha05,
              border: Border.all(color: AppColors.borderDefault),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.indigo300,
                  ),
                ),
                const SizedBox(width: 8),
                Text('Thinking…',
                    style: AppTypography.bodySm
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.onSend,
    required this.isSending,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isSending;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                enabled: !isSending,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                style: AppTypography.bodyMd,
                cursorColor: AppColors.indigo400,
                decoration: const InputDecoration(
                  hintText: 'Ask anything…',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              shape: const CircleBorder(),
              color: AppColors.indigo500,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: isSending ? null : onSend,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  child: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}
