import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/gradient_text.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../shell/app_top_bar.dart';
import '../files/data/file_models.dart';
import '../files/presentation/existing_files_picker.dart';
import '../files/providers/files_provider.dart';
import 'data/summary_models.dart';
import 'providers/summaries_providers.dart';

class SummariesPage extends ConsumerWidget {
  const SummariesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(summariesListControllerProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Summaries'),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(summariesListControllerProvider.notifier).refresh(),
          color: AppColors.indigo300,
          backgroundColor: AppColors.surface,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageHorizontal,
              AppSpacing.lg,
              AppSpacing.pageHorizontal,
              120,
            ),
            children: [
              const _SummaryHero().animate().fadeIn(duration: 400.ms),
              const SizedBox(height: AppSpacing.xl2),
              SectionHeader(
                title: 'Recent summaries',
                subtitle: state.isLoading && state.summaries.isEmpty
                    ? 'Loading…'
                    : '${state.summaries.length} ${state.summaries.length == 1 ? 'summary' : 'summaries'}',
                trailing: TextButton.icon(
                  onPressed: () => _openSheet(context),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.indigo300),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Generate'),
                ),
              ),
              if (state.isLoading && state.summaries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: LoadingView(message: 'Loading summaries…'),
                )
              else if (state.error != null && state.summaries.isEmpty)
                _ErrorCard(
                  message: state.error!,
                  onRetry: () => ref
                      .read(summariesListControllerProvider.notifier)
                      .refresh(),
                )
              else if (state.summaries.isEmpty)
                EmptyState(
                  icon: Icons.bolt_rounded,
                  title: 'No summaries yet',
                  message:
                      'Pick any PDF and Questionary AI will distill it into a clean outline you can revisit anytime.',
                  action: PrimaryButton(
                    label: 'Generate summary',
                    icon: Icons.auto_awesome_rounded,
                    size: PrimaryButtonSize.md,
                    expand: false,
                    onPressed: () => _openSheet(context),
                  ),
                )
              else
                for (var i = 0; i < state.summaries.length; i++) ...[
                  _SummaryTile(
                    summary: state.summaries[i],
                    isDeleting:
                        state.isDeleting(state.summaries[i].summaryId),
                  ),
                  if (i != state.summaries.length - 1)
                    const SizedBox(height: AppSpacing.md),
                ],
              if (state.summaries.isNotEmpty)
                const SizedBox(height: AppSpacing.xl2),
            ],
          ),
        ),
      ),
    );
  }

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: const _GenerateSummarySheet(),
      ),
    );
  }
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppPill(label: 'AI summaries', icon: Icons.auto_stories_rounded),
          const SizedBox(height: AppSpacing.md),
          GradientText(
            'Lectures, distilled.',
            style: AppTypography.headingMd,
            gradient: AppColors.headlineGradient,
          ),
          const SizedBox(height: 4),
          Text(
            'Turn any PDF into a clean, exam-ready summary in seconds.',
            style:
                AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends ConsumerWidget {
  const _SummaryTile({required this.summary, required this.isDeleting});

  final SummaryItem summary;
  final bool isDeleting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const accent = AppColors.indigo400;

    final tile = GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: (isDeleting || summary.summaryId.isEmpty)
          ? null
          : () => context.push(
                '/summaries/${summary.summaryId}',
                extra: summary.title,
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  color: accent.withValues(alpha: 0.15),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.menu_book_rounded,
                    color: accent, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary.title,
                        style: AppTypography.titleLg,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      isDeleting
                          ? 'Deleting…'
                          : '${summary.wordCount} words · ${summary.readTimeMinutes} min read',
                      style: AppTypography.captionMd.copyWith(
                        color: isDeleting
                            ? AppColors.warning
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Summary actions',
                onPressed: isDeleting ? null : () => _openMenu(context, ref),
                icon: isDeleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.indigo300,
                        ),
                      )
                    : const Icon(Icons.more_vert_rounded,
                        color: AppColors.textMuted),
              ),
            ],
          ),
          if (summary.snippet.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              summary.snippet,
              style:
                  AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              const AppPill(
                label: 'Outline',
                icon: Icons.list_alt_rounded,
                dense: true,
              ),
              const AppPill(
                label: 'AI',
                icon: Icons.auto_awesome_rounded,
                color: AppColors.purple300,
                background: AppColors.purpleAlpha10,
                dense: true,
              ),
              if (summary.keyPoints.isNotEmpty)
                AppPill(
                  label: '${summary.keyPoints.length} key points',
                  icon: Icons.bolt_rounded,
                  color: AppColors.warning,
                  background: AppColors.warning.withValues(alpha: 0.10),
                  dense: true,
                ),
            ],
          ),
        ],
      ),
    );

    return Opacity(
      opacity: isDeleting ? 0.6 : 1,
      child: GestureDetector(
        onLongPress: isDeleting ? null : () => _openMenu(context, ref),
        child: tile,
      ),
    );
  }

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    final action = await showModalBottomSheet<_SummaryMenuAction>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _SummaryMenuSheet(summary: summary),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case _SummaryMenuAction.open:
        if (summary.summaryId.isNotEmpty) {
          context.push(
            '/summaries/${summary.summaryId}',
            extra: summary.title,
          );
        }
        break;
      case _SummaryMenuAction.delete:
        await _confirmAndDelete(context, ref);
        break;
    }
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete summary?', style: AppTypography.titleLg),
        content: Text(
          'This permanently removes "${summary.title}". You won\'t be able to '
          'recover it from the app.',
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
    if (!context.mounted || confirmed != true) return;

    final ok = await ref
        .read(summariesListControllerProvider.notifier)
        .deleteSummary(summary);
    if (!context.mounted) return;
    if (ok) {
      _snack(context, message: 'Deleted "${summary.title}".', isError: false);
    } else {
      final err = ref.read(summariesListControllerProvider).error;
      _snack(context,
          message: err ?? 'Could not delete the summary.', isError: true);
    }
  }

  void _snack(
    BuildContext context, {
    required String message,
    required bool isError,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_rounded,
              color: isError ? AppColors.error : AppColors.success,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.surface,
      ),
    );
  }
}

enum _SummaryMenuAction { open, delete }

class _SummaryMenuSheet extends StatelessWidget {
  const _SummaryMenuSheet({required this.summary});

  final SummaryItem summary;

  @override
  Widget build(BuildContext context) {
    final canOpen = summary.summaryId.isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.indigoAlpha10,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(color: AppColors.indigoAlpha25),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.menu_book_rounded,
                      color: AppColors.indigo300, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(summary.title,
                          style: AppTypography.titleMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        '${summary.wordCount} words · ${summary.readTimeMinutes} min read',
                        style: AppTypography.captionMd
                            .copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppColors.borderSubtle, height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.menu_book_outlined,
                  color: AppColors.indigo300, size: 20),
              title: Text('Open summary',
                  style: AppTypography.bodyMd.copyWith(
                    color: canOpen
                        ? AppColors.textPrimary
                        : AppColors.textDisabled,
                  )),
              onTap: canOpen
                  ? () => Navigator.of(context).pop(_SummaryMenuAction.open)
                  : null,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_outline,
                  color: AppColors.error, size: 20),
              title: Text('Delete summary',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.error)),
              subtitle: Text(
                'Removes this summary permanently.',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.textMuted),
              ),
              onTap: () =>
                  Navigator.of(context).pop(_SummaryMenuAction.delete),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: AppColors.error.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.error, size: 18),
              const SizedBox(width: 8),
              Text('Could not load summaries',
                  style: AppTypography.titleMd
                      .copyWith(color: AppColors.error)),
            ],
          ),
          const SizedBox(height: 6),
          Text(message,
              style: AppTypography.bodySm
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Retry',
            icon: Icons.refresh_rounded,
            size: PrimaryButtonSize.md,
            expand: false,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _GenerateSummarySheet extends ConsumerStatefulWidget {
  const _GenerateSummarySheet();

  @override
  ConsumerState<_GenerateSummarySheet> createState() =>
      _GenerateSummarySheetState();
}

class _GenerateSummarySheetState extends ConsumerState<_GenerateSummarySheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  String _length = 'medium';
  List<PlatformFile> _devicePicked = const [];
  List<UploadedFile> _libraryPicked = const [];
  bool _resolvingLibrary = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDeviceFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() => _devicePicked = result.files);
  }

  Future<void> _pickFromLibrary() async {
    final picked = await ExistingFilesPicker.show(
      context,
      allowMultiple: true,
      title: 'Pick from My Files',
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    setState(() => _libraryPicked = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_devicePicked.isEmpty && _libraryPicked.isEmpty) {
      _snack('Pick at least one PDF first.', isError: true);
      return;
    }
    final files = <({String filename, List<int> bytes})>[
      for (final f in _devicePicked)
        if (f.bytes != null) (filename: f.name, bytes: f.bytes!),
    ];

    if (_libraryPicked.isNotEmpty) {
      setState(() => _resolvingLibrary = true);
      try {
        final filesNotifier = ref.read(filesControllerProvider.notifier);
        for (final f in _libraryPicked) {
          final bytes = await filesNotifier.downloadBytes(f.fileId);
          if (bytes.isEmpty) {
            throw Exception('${f.filename} was empty on download.');
          }
          files.add((filename: f.filename, bytes: bytes));
        }
      } catch (e) {
        if (mounted) _snack('Could not load existing file: $e', isError: true);
        return;
      } finally {
        if (mounted) setState(() => _resolvingLibrary = false);
      }
    }

    if (files.isEmpty) {
      _snack('Could not read the selected PDFs.', isError: true);
      return;
    }

    final controller = ref.read(summaryGenerationControllerProvider.notifier);
    final result = await controller.generate(
      files: files,
      title: _titleController.text.trim(),
      summaryLength: _length,
    );

    if (!mounted) return;
    final genState = ref.read(summaryGenerationControllerProvider);
    if (result != null) {
      Navigator.of(context).pop();
      _snack('Summary "${result.title}" is ready.');
    } else if (genState.error != null) {
      _snack(genState.error!, isError: true);
    }
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_rounded,
              color: isError ? AppColors.error : AppColors.success,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.surface,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final genState = ref.watch(summaryGenerationControllerProvider);
    final isBusy = genState.isGenerating || _resolvingLibrary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              GradientText(
                'AI Summary',
                style: AppTypography.headingSm,
                gradient: AppColors.headlineGradient,
              ),
              const SizedBox(height: 4),
              Text("Pick PDFs and we'll write a clean outline.",
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              _SourceTile(
                title: _devicePicked.isEmpty
                    ? 'Pick PDFs from device'
                    : '${_devicePicked.length} PDF${_devicePicked.length == 1 ? '' : 's'} from device',
                subtitle: _devicePicked.isEmpty
                    ? 'You can pick multiple PDFs.'
                    : _devicePicked.map((f) => f.name).join(', '),
                icon: Icons.folder_open_rounded,
                onTap: isBusy ? null : _pickDeviceFiles,
              ),
              const SizedBox(height: 8),
              _SourceTile(
                title: _libraryPicked.isEmpty
                    ? 'Or pick from My Files'
                    : '${_libraryPicked.length} from My Files',
                subtitle: _libraryPicked.isEmpty
                    ? 'Reuse PDFs you already uploaded.'
                    : _libraryPicked.map((f) => f.filename).join(', '),
                icon: Icons.cloud_done_outlined,
                onTap: isBusy ? null : _pickFromLibrary,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Summary title',
                hint: 'e.g. Concurrency in Operating Systems',
                controller: _titleController,
                enabled: !isBusy,
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Title is required.';
                  if (s.length > 200) return 'Title must be ≤ 200 chars.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text('Length',
                  style: AppTypography.labelMd
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in const ['brief', 'medium', 'detailed'])
                    ChoiceChip(
                      label: Text(_humanLength(option)),
                      selected: _length == option,
                      onSelected: isBusy
                          ? null
                          : (_) => setState(() => _length = option),
                    ),
                ],
              ),
              if (genState.error != null) ...[
                const SizedBox(height: 12),
                _InlineError(message: genState.error!),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: isBusy ? 'Generating…' : 'Generate summary',
                icon: Icons.auto_awesome_rounded,
                isLoading: isBusy,
                onPressed: isBusy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _humanLength(String key) {
    switch (key) {
      case 'brief':
        return 'Brief (~250 words)';
      case 'detailed':
        return 'Detailed (~1200 words)';
      case 'medium':
      default:
        return 'Medium (~600 words)';
    }
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.indigoAlpha10,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.indigoAlpha25),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: AppColors.indigo300, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMd,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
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
