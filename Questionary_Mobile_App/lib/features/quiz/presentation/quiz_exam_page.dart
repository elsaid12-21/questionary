import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/glow_background.dart';
import '../../../core/widgets/gradient_text.dart';
import '../../../core/widgets/primary_button.dart';
import '../data/quiz_models.dart';
import '../providers/quiz_session_provider.dart';

/// Full-screen quiz/exam experience for a single question set.
///
/// Lives outside the bottom-nav shell so it occupies the whole screen.
/// Manages the loading → playing → submitting → result lifecycle via
/// [QuizSessionController].
class QuizExamPage extends ConsumerWidget {
  const QuizExamPage({super.key, required this.setId});

  final String setId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quizSessionControllerProvider(setId));
    return GlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: switch (state.phase) {
            QuizSessionPhase.loading =>
              const _LoadingView(message: 'Loading quiz…'),
            QuizSessionPhase.failed => _FailedView(
                error: state.error ?? 'Something went wrong.',
                setId: setId,
              ),
            QuizSessionPhase.playing => _PlayingView(setId: setId),
            QuizSessionPhase.submitting =>
              const _LoadingView(message: 'Grading your answers…'),
            QuizSessionPhase.result => _ResultView(setId: setId),
          },
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: LoadingView(message: message),
    );
  }
}

class _FailedView extends ConsumerWidget {
  const _FailedView({required this.error, required this.setId});

  final String error;
  final String setId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.close_rounded,
                  color: AppColors.textPrimary),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(height: AppSpacing.xl3),
          EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Could not start the quiz',
            message: error,
            action: PrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              size: PrimaryButtonSize.md,
              expand: false,
              onPressed: () => ref
                  .read(quizSessionControllerProvider(setId).notifier)
                  .retryStart(),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Playing
// ===========================================================================

class _PlayingView extends ConsumerWidget {
  const _PlayingView({required this.setId});

  final String setId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller =
        ref.read(quizSessionControllerProvider(setId).notifier);
    final state = ref.watch(quizSessionControllerProvider(setId));
    final session = state.session!;
    final question = state.currentQuestion!;
    final selected = state.answers[question.questionId] ?? -1;
    final progress = (state.currentIndex + 1) / state.totalQuestions;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
      ),
      child: Column(
        children: [
          _ExamHeader(
            title: state.isRevision ? 'Revision · ${session.title}' : session.title,
            subtitle:
                'Question ${state.currentIndex + 1} of ${state.totalQuestions}',
            onClose: () => _confirmExit(context),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppColors.borderSubtle,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.indigo400,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (state.error != null) ...[
            _InlineError(message: state.error!),
            const SizedBox(height: AppSpacing.md),
          ],
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlassCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      question.questionText,
                      style: AppTypography.titleLg
                          .copyWith(height: 1.45, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (var i = 0; i < question.options.length; i++) ...[
                    _OptionTile(
                      index: i,
                      label: question.options[i],
                      selected: selected == i,
                      onTap: () => controller.selectAnswer(i),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextButton.icon(
                    onPressed: selected >= 0
                        ? () => controller.selectAnswer(-1)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 18),
                    label: const Text('Skip this question'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _NavRow(
            currentIndex: state.currentIndex,
            total: state.totalQuestions,
            answeredCount: state.answeredCount,
            isLast: state.isLastQuestion,
            onPrev: state.currentIndex > 0 ? controller.previous : null,
            onNext: state.isLastQuestion
                ? null
                : () {
                    controller.next();
                  },
            onSubmit: state.isLastQuestion ? controller.submit : null,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Future<void> _confirmExit(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Leave quiz?', style: AppTypography.titleLg),
        content: Text(
          'Your progress will be lost. The session is saved on the server, but answers you have not submitted will be discarded.',
          style: AppTypography.bodyMd
              .copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text('Stay',
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text('Leave',
                style:
                    AppTypography.bodyMd.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (leave == true && context.mounted) Navigator.of(context).maybePop();
  }
}

class _ExamHeader extends StatelessWidget {
  const _ExamHeader({
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  final String title;
  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded, color: AppColors.textPrimary),
            onPressed: onClose,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTypography.titleLg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  subtitle,
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.index,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final letter = String.fromCharCode('A'.codeUnitAt(0) + index);
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: selected ? AppColors.indigo400 : null,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? AppColors.indigoAlpha25
                  : AppColors.whiteAlpha05,
              border: Border.all(
                color: selected
                    ? AppColors.indigo400
                    : AppColors.borderDefault,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              letter,
              style: AppTypography.captionMd.copyWith(
                color: selected
                    ? AppColors.indigo300
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                label,
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.textPrimary, height: 1.4),
              ),
            ),
          ),
          if (selected)
            const Icon(Icons.check_circle_rounded,
                color: AppColors.indigo300, size: 20),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.currentIndex,
    required this.total,
    required this.answeredCount,
    required this.isLast,
    required this.onPrev,
    required this.onNext,
    required this.onSubmit,
  });

  final int currentIndex;
  final int total;
  final int answeredCount;
  final bool isLast;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextButton.icon(
            onPressed: onPrev,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
            label: const Text('Previous'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              disabledForegroundColor: AppColors.textDisabled,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            '$answeredCount / $total answered',
            style: AppTypography.captionMd
                .copyWith(color: AppColors.textMuted),
          ),
        ),
        Expanded(
          child: PrimaryButton(
            label: isLast ? 'Submit' : 'Next',
            icon: isLast
                ? Icons.check_circle_rounded
                : Icons.arrow_forward_rounded,
            size: PrimaryButtonSize.md,
            onPressed: isLast ? onSubmit : onNext,
          ),
        ),
      ],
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

// ===========================================================================
// Result
// ===========================================================================

class _ResultView extends ConsumerWidget {
  const _ResultView({required this.setId});

  final String setId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quizSessionControllerProvider(setId));
    final controller =
        ref.read(quizSessionControllerProvider(setId).notifier);
    final result = state.result!;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          _ExamHeader(
            title: state.isRevision ? 'Revision results' : 'Quiz complete',
            subtitle: result.title,
            onClose: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: AppSpacing.md),
          GlassCard(
            glow: true,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GradientText(
                  '${result.percentage.toStringAsFixed(0)}%',
                  style: AppTypography.headingLg,
                  gradient: AppColors.headlineGradient,
                ),
                const SizedBox(height: 4),
                Text(
                  '${result.correctCount} correct · ${result.wrongCount} wrong'
                  '${result.timeTakenSeconds != null ? ' · ${_formatDuration(result.timeTakenSeconds!)}' : ''}',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: PrimaryButton(
                        label: 'Done',
                        icon: Icons.check_rounded,
                        size: PrimaryButtonSize.md,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    if (result.wrongQuestionIds.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: PrimaryButton(
                          label: 'Retry wrong',
                          icon: Icons.refresh_rounded,
                          size: PrimaryButtonSize.md,
                          onPressed: controller.startRevision,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < result.results.length; i++) ...[
            _ReviewCard(index: i, item: result.results[i]),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  static String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (m == 0) return '${s}s';
    return '${m}m ${s.toString().padLeft(2, '0')}s';
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.index, required this.item});

  final int index;
  final QuestionResult item;

  @override
  Widget build(BuildContext context) {
    final accent =
        item.isCorrect ? AppColors.success : AppColors.error;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.2),
                ),
                alignment: Alignment.center,
                child: Icon(
                  item.isCorrect
                      ? Icons.check_rounded
                      : Icons.close_rounded,
                  color: accent,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Question ${index + 1}',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(item.questionText,
              style: AppTypography.titleMd.copyWith(height: 1.4)),
          const SizedBox(height: 12),
          for (var i = 0; i < item.options.length; i++)
            _ReviewOption(
              index: i,
              label: item.options[i],
              isCorrect: i == item.correctAnswer,
              isUserChoice: i == item.userAnswer,
            ),
          if (item.explanation != null && item.explanation!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.whiteAlpha02,
                borderRadius: BorderRadius.circular(AppRadii.sm),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline_rounded,
                      color: AppColors.warning, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.explanation!,
                      style: AppTypography.bodySm
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewOption extends StatelessWidget {
  const _ReviewOption({
    required this.index,
    required this.label,
    required this.isCorrect,
    required this.isUserChoice,
  });

  final int index;
  final String label;
  final bool isCorrect;
  final bool isUserChoice;

  @override
  Widget build(BuildContext context) {
    final letter = String.fromCharCode('A'.codeUnitAt(0) + index);
    Color bg = AppColors.whiteAlpha02;
    Color border = AppColors.borderDefault;
    IconData? trailing;
    Color trailingColor = AppColors.textMuted;
    if (isCorrect) {
      bg = AppColors.success.withValues(alpha: 0.08);
      border = AppColors.success.withValues(alpha: 0.45);
      trailing = Icons.check_circle_rounded;
      trailingColor = AppColors.success;
    } else if (isUserChoice) {
      bg = AppColors.error.withValues(alpha: 0.08);
      border = AppColors.error.withValues(alpha: 0.45);
      trailing = Icons.cancel_rounded;
      trailingColor = AppColors.error;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.whiteAlpha05,
                border: Border.all(color: border),
              ),
              alignment: Alignment.center,
              child: Text(
                letter,
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.textPrimary, height: 1.35),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Icon(trailing, color: trailingColor, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}
