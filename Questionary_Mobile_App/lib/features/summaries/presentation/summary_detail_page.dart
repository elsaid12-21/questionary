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
import '../../../core/widgets/section_header.dart';
import '../data/summary_models.dart';
import '../providers/summaries_providers.dart';

/// Full-screen summary reader.
///
/// The list page may show a summary snippet, but this screen always fetches
/// the canonical detail from `GET /summaries/{summary_id}` so generated and
/// previously saved summaries share the same read path.
class SummaryDetailPage extends ConsumerStatefulWidget {
  const SummaryDetailPage({
    super.key,
    required this.summaryId,
    this.initialTitle,
  });

  final String summaryId;
  final String? initialTitle;

  @override
  ConsumerState<SummaryDetailPage> createState() => _SummaryDetailPageState();
}

class _SummaryDetailPageState extends ConsumerState<SummaryDetailPage> {
  bool _deleting = false;

  Future<void> _confirmAndDelete(SummaryItem summary) async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete summary?', style: AppTypography.titleLg),
        content: Text(
          'This permanently removes "${summary.title}". You won\'t be able '
          'to recover it from the app.',
          style:
              AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text('Cancel',
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text('Delete',
                style:
                    AppTypography.bodyMd.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _deleting = true);
    final ok = await ref
        .read(summariesListControllerProvider.notifier)
        .deleteSummary(summary);
    if (!mounted) return;
    setState(() => _deleting = false);

    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('Deleted "${summary.title}".')),
            ],
          ),
        ),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } else {
      final err = ref.read(summariesListControllerProvider).error ??
          'Could not delete the summary.';
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Row(
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.error, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(err)),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(summaryDetailControllerProvider(widget.summaryId));

    return GlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: state.isLoading && state.summary == null
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: LoadingView(message: 'Loading summary…'),
                )
              : state.error != null && state.summary == null
                  ? _ErrorView(
                      summaryId: widget.summaryId,
                      message: state.error!,
                    )
                  : _ReaderView(
                      summary: state.summary!,
                      initialTitle: widget.initialTitle,
                      deleting: _deleting,
                      onDelete: () => _confirmAndDelete(state.summary!),
                    ),
        ),
      ),
    );
  }
}

class _ErrorView extends ConsumerWidget {
  const _ErrorView({required this.summaryId, required this.message});

  final String summaryId;
  final String message;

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
              icon:
                  const Icon(Icons.close_rounded, color: AppColors.textPrimary),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(height: AppSpacing.xl3),
          EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Could not open summary',
            message: message,
            action: PrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              size: PrimaryButtonSize.md,
              expand: false,
              onPressed: () => ref
                  .read(summaryDetailControllerProvider(summaryId).notifier)
                  .load(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReaderView extends StatelessWidget {
  const _ReaderView({
    required this.summary,
    required this.deleting,
    required this.onDelete,
    this.initialTitle,
  });

  final SummaryItem summary;
  final String? initialTitle;
  final bool deleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        AppSpacing.md,
        AppSpacing.pageHorizontal,
        AppSpacing.xl2,
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon:
                  const Icon(Icons.close_rounded, color: AppColors.textPrimary),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                initialTitle ?? summary.title,
                style: AppTypography.titleLg,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: 'Delete summary',
              onPressed: deleting ? null : onDelete,
              icon: deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.error,
                      ),
                    )
                  : const Icon(Icons.delete_outline,
                      color: AppColors.error),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassCard(
          glow: true,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientText(
                summary.title,
                style: AppTypography.headingMd,
                gradient: AppColors.headlineGradient,
              ),
              const SizedBox(height: 8),
              Text(
                '${summary.wordCount} words · ${summary.readTimeMinutes} min read',
                style:
                    AppTypography.bodySm.copyWith(color: AppColors.textMuted),
              ),
              if (summary.sourceFiles.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final source in summary.sourceFiles.take(4))
                      AppPill(
                        label: source,
                        icon: Icons.picture_as_pdf_rounded,
                        dense: true,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (summary.keyPoints.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          GlassCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Key points', style: AppTypography.titleLg),
                const SizedBox(height: AppSpacing.md),
                for (final point in summary.keyPoints) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.bolt_rounded,
                          color: AppColors.warning, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          point,
                          style: AppTypography.bodyMd
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            summary.content.trim().isEmpty
                ? 'This summary has no content yet.'
                : summary.content.trim(),
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.textPrimary,
              height: 1.55,
            ),
          ),
        ),
      ],
    );
  }
}
