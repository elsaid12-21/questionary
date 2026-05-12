import 'dart:math' as math;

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
import '../data/flashcard_models.dart';
import '../providers/deck_review_provider.dart';

/// Full-screen flashcard review experience for one deck.
///
/// Uses [DeckReviewController] for state. Renders five phases:
/// loading, reviewing (flip card + nav), finished, failed, empty.
class FlashcardReviewPage extends ConsumerWidget {
  const FlashcardReviewPage({
    super.key,
    required this.deckId,
    this.deckTitle,
  });

  final String deckId;
  final String? deckTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deckReviewControllerProvider(deckId));
    return GlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: switch (state.phase) {
            DeckReviewPhase.loading => const _LoadingView(
                message: 'Loading flashcards…'),
            DeckReviewPhase.failed => _FailedView(
                deckId: deckId,
                error: state.error ?? 'Something went wrong.',
              ),
            DeckReviewPhase.empty => _EmptyView(
                deckId: deckId,
                deckTitle: deckTitle,
              ),
            DeckReviewPhase.reviewing => _ReviewingView(
                deckId: deckId,
                deckTitle: deckTitle,
              ),
            DeckReviewPhase.finished => _FinishedView(
                deckId: deckId,
                deckTitle: deckTitle,
              ),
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
  const _FailedView({required this.deckId, required this.error});

  final String deckId;
  final String error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          _CloseRow(onClose: () => Navigator.of(context).maybePop()),
          const SizedBox(height: AppSpacing.xl3),
          EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Could not load this deck',
            message: error,
            action: PrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              size: PrimaryButtonSize.md,
              expand: false,
              onPressed: () =>
                  ref.read(deckReviewControllerProvider(deckId).notifier).load(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.deckId, required this.deckTitle});

  final String deckId;
  final String? deckTitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          _CloseRow(
            onClose: () => Navigator.of(context).maybePop(),
            title: deckTitle,
          ),
          const SizedBox(height: AppSpacing.xl3),
          const EmptyState(
            icon: Icons.layers_clear_rounded,
            title: 'This deck is empty',
            message:
                'There are no cards in this deck yet. Generate some via the AI sheet on the Flashcards tab and come back.',
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Reviewing
// ===========================================================================

class _ReviewingView extends ConsumerWidget {
  const _ReviewingView({required this.deckId, required this.deckTitle});

  final String deckId;
  final String? deckTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deckReviewControllerProvider(deckId));
    final controller =
        ref.read(deckReviewControllerProvider(deckId).notifier);
    final card = state.currentCard;
    if (card == null) {
      return const _LoadingView(message: 'Preparing cards…');
    }
    final progress = (state.currentIndex + 1) / state.total;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
      ),
      child: Column(
        children: [
          _ReviewHeader(
            title: deckTitle ?? 'Flashcards',
            subtitle:
                'Card ${state.currentIndex + 1} of ${state.total}${state.shuffled ? ' · shuffled' : ''}',
            onClose: () => Navigator.of(context).maybePop(),
            trailing: IconButton(
              tooltip: 'Shuffle',
              icon: const Icon(Icons.shuffle_rounded,
                  color: AppColors.textPrimary),
              onPressed: controller.shuffle,
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppColors.borderSubtle,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.purple400,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Expanded(
            child: Center(
              child: _FlipCard(
                card: card,
                flipped: state.flipped,
                onTap: controller.flip,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            state.flipped
                ? 'Tap card to flip back'
                : 'Tap card to reveal answer',
            style: AppTypography.captionMd
                .copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          _MarkRow(
            currentMark: state.knownIds.contains(card.cardId)
                ? _Mark.known
                : (state.againIds.contains(card.cardId)
                    ? _Mark.again
                    : null),
            onAgain: controller.markAgain,
            onKnown: controller.markKnown,
          ),
          const SizedBox(height: AppSpacing.md),
          _NavRow(
            isFirst: state.isFirst,
            isLast: state.isLast,
            reviewed: state.reviewed,
            total: state.total,
            onPrev: state.isFirst ? null : controller.previous,
            onNext: controller.next,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({
    required this.title,
    required this.subtitle,
    required this.onClose,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final VoidCallback onClose;
  final Widget trailing;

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
          trailing,
        ],
      ),
    );
  }
}

class _CloseRow extends StatelessWidget {
  const _CloseRow({required this.onClose, this.title});

  final VoidCallback onClose;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded, color: AppColors.textPrimary),
          onPressed: onClose,
        ),
        if (title != null) ...[
          const SizedBox(width: 4),
          Expanded(
            child: Text(title!,
                style: AppTypography.titleLg,
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ],
    );
  }
}

class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.card,
    required this.flipped,
    required this.onTap,
  });

  final DeckCard card;
  final bool flipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        // 0 → front, 1 → back. Animates a 180° flip on the Y axis.
        tween: Tween(begin: 0, end: flipped ? 1 : 0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
        builder: (context, value, _) {
          final isBack = value > 0.5;
          final transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY(value * math.pi);
          // The back face needs to be mirrored so its content reads right.
          final innerTransform = isBack
              ? (Matrix4.identity()..rotateY(math.pi))
              : Matrix4.identity();

          return Transform(
            transform: transform,
            alignment: Alignment.center,
            child: Transform(
              transform: innerTransform,
              alignment: Alignment.center,
              child: isBack
                  ? _CardFace(
                      key: const ValueKey('back'),
                      label: 'Answer',
                      labelIcon: Icons.lightbulb_rounded,
                      labelColor: AppColors.warning,
                      title: card.hasBack ? card.back : '— No answer —',
                      hints: card.hints,
                    )
                  : _CardFace(
                      key: const ValueKey('front'),
                      label: 'Question',
                      labelIcon: Icons.help_outline_rounded,
                      labelColor: AppColors.indigo300,
                      title: card.front,
                      hints: const [],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({
    super.key,
    required this.label,
    required this.labelIcon,
    required this.labelColor,
    required this.title,
    required this.hints,
  });

  final String label;
  final IconData labelIcon;
  final Color labelColor;
  final String title;
  final List<String> hints;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: GlassCard(
        glow: true,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(labelIcon, color: labelColor, size: 16),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTypography.captionMd
                      .copyWith(color: labelColor, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              style: AppTypography.headingSm.copyWith(height: 1.45),
            ),
            if (hints.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              for (final h in hints)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.bolt_rounded,
                          color: AppColors.indigo300, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          h,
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
      ),
    );
  }
}

enum _Mark { again, known }

class _MarkRow extends StatelessWidget {
  const _MarkRow({
    required this.currentMark,
    required this.onAgain,
    required this.onKnown,
  });

  final _Mark? currentMark;
  final VoidCallback onAgain;
  final VoidCallback onKnown;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MarkButton(
            label: 'Again',
            icon: Icons.replay_rounded,
            color: AppColors.error,
            selected: currentMark == _Mark.again,
            onTap: onAgain,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MarkButton(
            label: 'I know it',
            icon: Icons.check_rounded,
            color: AppColors.success,
            selected: currentMark == _Mark.known,
            onTap: onKnown,
          ),
        ),
      ],
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.16)
                : AppColors.whiteAlpha02,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.6)
                  : AppColors.borderDefault,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(label,
                  style:
                      AppTypography.bodyMd.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.isFirst,
    required this.isLast,
    required this.reviewed,
    required this.total,
    required this.onPrev,
    required this.onNext,
  });

  final bool isFirst;
  final bool isLast;
  final int reviewed;
  final int total;
  final VoidCallback? onPrev;
  final VoidCallback onNext;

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
            '$reviewed / $total reviewed',
            style: AppTypography.captionMd
                .copyWith(color: AppColors.textMuted),
          ),
        ),
        Expanded(
          child: PrimaryButton(
            label: isLast ? 'Finish' : 'Next',
            icon: isLast
                ? Icons.check_circle_rounded
                : Icons.arrow_forward_rounded,
            size: PrimaryButtonSize.md,
            onPressed: onNext,
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
// Finished
// ===========================================================================

class _FinishedView extends ConsumerWidget {
  const _FinishedView({required this.deckId, required this.deckTitle});

  final String deckId;
  final String? deckTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deckReviewControllerProvider(deckId));
    final controller =
        ref.read(deckReviewControllerProvider(deckId).notifier);
    final knownCount = state.knownIds.length;
    final againCount = state.againIds.length;
    final unmarked = state.total - knownCount - againCount;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          _CloseRow(
            onClose: () => Navigator.of(context).maybePop(),
            title: deckTitle,
          ),
          const SizedBox(height: AppSpacing.lg),
          GlassCard(
            glow: true,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GradientText(
                  'Nice work!',
                  style: AppTypography.headingLg,
                  gradient: AppColors.headlineGradient,
                ),
                const SizedBox(height: 6),
                Text(
                  'You finished reviewing ${state.total} card${state.total == 1 ? '' : 's'}.',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    _Stat(
                      label: 'Known',
                      value: knownCount,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _Stat(
                      label: 'Again',
                      value: againCount,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _Stat(
                      label: 'Skipped',
                      value: unmarked,
                      color: AppColors.textMuted,
                    ),
                  ],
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
                    if (againCount > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: PrimaryButton(
                          label: 'Review again',
                          icon: Icons.refresh_rounded,
                          size: PrimaryButtonSize.md,
                          onPressed: controller.restartAgainOnly,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: PrimaryButton(
                          label: 'Restart',
                          icon: Icons.refresh_rounded,
                          size: PrimaryButtonSize.md,
                          onPressed: () => controller.restart(),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.whiteAlpha02,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: AppTypography.headingSm.copyWith(color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTypography.captionMd
                  .copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
