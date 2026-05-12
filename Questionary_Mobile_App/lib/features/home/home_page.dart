import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/activity_log.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/feature_card.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/gradient_text.dart';
import '../../core/widgets/section_header.dart';
import '../../shell/app_top_bar.dart';
import '../auth/providers/auth_provider.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final activity = ref.watch(activityControllerProvider);
    // Prefer the username over the email-fallback `displayName`, so the
    // greeting reads "Hi, <username>" instead of "Hi, alice@example.com".
    final username = auth.user?.username;
    final greetingName = (username != null && username.isNotEmpty)
        ? username
        : 'there';
    final continueEntry = _findContinueEntry(activity.recent);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Questionary'),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            AppSpacing.lg,
            AppSpacing.pageHorizontal,
            120,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Hero(displayName: greetingName)
                  .animate()
                  .fadeIn(duration: 400.ms)
                  .moveY(begin: 12, end: 0, duration: 400.ms),
              const SizedBox(height: AppSpacing.xl),
              _StatsRow(activity: activity)
                  .animate(delay: 100.ms)
                  .fadeIn(duration: 400.ms),
              const SizedBox(height: AppSpacing.xl2),
              const SectionHeader(
                title: 'Continue learning',
                subtitle: 'Pick up where you left off',
              ),
              if (continueEntry != null)
                _ContinueLearningCard(entry: continueEntry)
              else
                const _ContinueLearningEmpty(),
              const SizedBox(height: AppSpacing.xl2),
              const SectionHeader(
                title: 'AI shortcuts',
                subtitle: 'Generate study material in seconds',
              ),
              GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 1.05,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  FeatureCard(
                    icon: Icons.psychology_alt_rounded,
                    title: 'Generate Quiz',
                    description: 'Turn any PDF into a quiz with AI.',
                    onTap: () => context.go('/quiz'),
                  ),
                  FeatureCard(
                    icon: Icons.style_rounded,
                    title: 'Smart Flashcards',
                    description: 'Spaced repetition decks tailored to you.',
                    accent: AppColors.purple400,
                    onTap: () => context.go('/flashcards'),
                  ),
                  FeatureCard(
                    icon: Icons.menu_book_rounded,
                    title: 'Summaries',
                    description: 'Distill long lectures into key takeaways.',
                    onTap: () => context.go('/summaries'),
                  ),
                  FeatureCard(
                    icon: Icons.upload_file_rounded,
                    title: 'Upload PDF',
                    description: 'Add a lecture and let AI do the work.',
                    accent: AppColors.purple400,
                    onTap: () => context.go('/files'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl2),
              const SectionHeader(title: 'Recent activity'),
              _RecentActivity(entries: activity.recent),
            ],
          ),
        ),
      ),
    );
  }

  /// Picks the most recent entry that points at a deck/set/summary so the
  /// "Continue learning" card has something meaningful to deep-link to.
  ActivityEntry? _findContinueEntry(List<ActivityEntry> entries) {
    for (final e in entries) {
      if (e.targetId == null) continue;
      switch (e.targetKind) {
        case 'deck':
        case 'set':
        case 'summary':
          return e;
      }
    }
    return null;
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.indigoAlpha10,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.indigoAlpha25),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  color: AppColors.indigo300, size: 14),
              const SizedBox(width: 6),
              Text(
                'AI-Powered Learning',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.indigo300),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Hi, $displayName',
            style: AppTypography.bodyMd
                .copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        GradientText(
          'Master anything\nwith Questionary',
          style: AppTypography.headingXl,
          gradient: AppColors.headlineGradient,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Transform your study sessions with intelligent flashcards, AI-generated summaries, and smart quizzes.',
          style:
              AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.activity});

  final ActivitySnapshot activity;

  @override
  Widget build(BuildContext context) {
    final streak = activity.streakDays;
    final cards = activity.cardsReviewed;
    return Row(
      children: [
        Expanded(
          child: StatCard(
            label: 'Study streak',
            value: streak == 0
                ? 'Start today'
                : '$streak ${streak == 1 ? 'day' : 'days'}',
            icon: Icons.local_fire_department_rounded,
            iconColor: AppColors.warning,
            trend: streak > 0 ? 'Keep it going' : null,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: StatCard(
            label: 'Cards reviewed',
            value: cards == 0 ? '0' : '$cards',
            icon: Icons.style_rounded,
            iconColor: AppColors.indigo300,
          ),
        ),
      ],
    );
  }
}

class _ContinueLearningCard extends StatelessWidget {
  const _ContinueLearningCard({required this.entry});

  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final (icon, accent, label) = _meta(entry);
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () => _open(context),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              gradient: AppColors.brandGradient,
              boxShadow: const [
                BoxShadow(
                  color: AppColors.indigoAlpha40,
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title.replaceFirst(RegExp(r'^[^·]+·\s*'), ''),
                  style: AppTypography.titleLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(label,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.textSecondary,
                    )),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Icon(Icons.arrow_forward_ios_rounded,
              color: accent, size: 16),
        ],
      ),
    );
  }

  void _open(BuildContext context) {
    final id = entry.targetId;
    if (id == null) return;
    switch (entry.targetKind) {
      case 'deck':
        context.push('/flashcards/$id/review');
        break;
      case 'set':
        context.push('/quiz/$id/play');
        break;
      case 'summary':
        context.push('/summaries/$id');
        break;
    }
  }

  static (IconData, Color, String) _meta(ActivityEntry entry) {
    switch (entry.targetKind) {
      case 'deck':
        return (
          Icons.style_rounded,
          AppColors.purple300,
          'Resume flashcard review',
        );
      case 'set':
        return (
          Icons.quiz_rounded,
          AppColors.indigo300,
          'Resume this quiz',
        );
      case 'summary':
        return (
          Icons.menu_book_rounded,
          AppColors.indigo300,
          'Open the summary',
        );
      default:
        return (
          Icons.menu_book_rounded,
          AppColors.indigo300,
          'Open',
        );
    }
  }
}

class _ContinueLearningEmpty extends StatelessWidget {
  const _ContinueLearningEmpty();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              color: AppColors.whiteAlpha05,
              border: Border.all(color: AppColors.borderDefault),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.bolt_rounded,
                color: AppColors.textMuted, size: 22),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nothing to resume yet',
                    style: AppTypography.titleMd),
                const SizedBox(height: 4),
                Text(
                  'Generate a quiz, deck, or summary to see it here.',
                  style: AppTypography.bodySm
                      .copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentActivity extends ConsumerWidget {
  const _RecentActivity({required this.entries});

  final List<ActivityEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (entries.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.whiteAlpha05,
                borderRadius: BorderRadius.circular(AppRadii.sm),
                border: Border.all(color: AppColors.borderDefault),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.history_rounded,
                  color: AppColors.textMuted, size: 18),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No activity yet',
                      style: AppTypography.titleMd),
                  const SizedBox(height: 2),
                  Text(
                    'Quizzes, decks and summaries you create will show up here.',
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

    final visible = entries.take(8).toList(growable: false);
    return Column(
      children: [
        for (var i = 0; i < visible.length; i++) ...[
          _ActivityItem(
            entry: visible[i],
            onRemove: () =>
                ref.read(activityControllerProvider.notifier).removeEntry(
                      visible[i].id,
                    ),
          ),
          if (i != visible.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _ActivityItem extends StatelessWidget {
  const _ActivityItem({required this.entry, required this.onRemove});

  final ActivityEntry entry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _visualsFor(entry.kind);
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => _open(context),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.whiteAlpha05,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.borderDefault),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title,
                    style: AppTypography.titleMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle ?? _relativeTime(entry.timestamp),
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded,
                color: AppColors.textMuted),
            tooltip: 'Activity actions',
            onPressed: () => _openMenu(context),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context) {
    final id = entry.targetId;
    if (id == null) return;
    switch (entry.targetKind) {
      case 'deck':
        context.push('/flashcards/$id/review');
        break;
      case 'set':
        context.push('/quiz/$id/play');
        break;
      case 'summary':
        context.push('/summaries/$id');
        break;
    }
  }

  Future<void> _openMenu(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDefault,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.delete_outline,
                    color: AppColors.error),
                title: Text('Remove from activity',
                    style: AppTypography.bodyMd
                        .copyWith(color: AppColors.error)),
                subtitle: Text(
                  'Hides this entry from your home feed. The underlying item is not deleted.',
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  onRemove();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static (IconData, Color) _visualsFor(ActivityKind kind) {
    switch (kind) {
      case ActivityKind.cardReviewed:
        return (Icons.style_rounded, AppColors.indigo300);
      case ActivityKind.deckGenerated:
        return (Icons.auto_awesome_rounded, AppColors.purple300);
      case ActivityKind.deckDeleted:
        return (Icons.delete_outline, AppColors.error);
      case ActivityKind.quizCompleted:
        return (Icons.check_circle_rounded, AppColors.success);
      case ActivityKind.quizGenerated:
        return (Icons.psychology_alt_rounded, AppColors.indigo300);
      case ActivityKind.quizDeleted:
        return (Icons.delete_outline, AppColors.error);
      case ActivityKind.summaryGenerated:
        return (Icons.menu_book_rounded, AppColors.purple300);
      case ActivityKind.summaryOpened:
        return (Icons.menu_book_rounded, AppColors.indigo300);
      case ActivityKind.summaryDeleted:
        return (Icons.delete_outline, AppColors.error);
      case ActivityKind.fileUploaded:
        return (Icons.cloud_upload_rounded, AppColors.indigo300);
      case ActivityKind.fileDeleted:
        return (Icons.delete_outline, AppColors.error);
      case ActivityKind.folderCreated:
        return (Icons.create_new_folder_rounded, AppColors.indigo300);
      case ActivityKind.folderRenamed:
        return (Icons.drive_file_rename_outline_rounded,
            AppColors.indigo300);
      case ActivityKind.folderDeleted:
        return (Icons.folder_off_rounded, AppColors.error);
    }
  }

  static String _relativeTime(DateTime when) {
    final now = DateTime.now();
    final diff = now.difference(when);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} ${diff.inMinutes == 1 ? 'min' : 'mins'} ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} ${diff.inHours == 1 ? 'hour' : 'hours'} ago';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago';
    }
    final weeks = (diff.inDays / 7).floor();
    if (weeks < 5) return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    return '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';
  }
}
