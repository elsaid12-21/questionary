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
import 'data/quiz_models.dart';
import 'providers/quiz_providers.dart';

class QuizPage extends ConsumerWidget {
  const QuizPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quizListControllerProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'Quiz'),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(quizListControllerProvider.notifier).refresh(),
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
              const _QuizHero().animate().fadeIn(duration: 400.ms),
              const SizedBox(height: AppSpacing.xl2),
              SectionHeader(
                title: 'Your question sets',
                subtitle: state.isLoading && state.sets.isEmpty
                    ? 'Loading…'
                    : '${state.sets.length} ${state.sets.length == 1 ? 'set' : 'sets'}',
                trailing: TextButton.icon(
                  onPressed: () => _openAiSheet(context),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.indigo300),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Generate'),
                ),
              ),
              if (state.isLoading && state.sets.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: LoadingView(message: 'Loading question sets…'),
                )
              else if (state.error != null && state.sets.isEmpty)
                _ErrorCard(
                  message: state.error!,
                  onRetry: () =>
                      ref.read(quizListControllerProvider.notifier).refresh(),
                )
              else if (state.sets.isEmpty)
                EmptyState(
                  icon: Icons.lightbulb_outline_rounded,
                  title: 'No question sets yet',
                  message:
                      'Upload a PDF and let AI generate a tailored quiz with multiple-choice questions.',
                  action: PrimaryButton(
                    label: 'Generate with AI',
                    icon: Icons.auto_awesome_rounded,
                    size: PrimaryButtonSize.md,
                    expand: false,
                    onPressed: () => _openAiSheet(context),
                  ),
                )
              else
                for (var i = 0; i < state.sets.length; i++) ...[
                  _QuestionSetTile(
                    set: state.sets[i],
                    isDeleting: state.isDeleting(state.sets[i].setId),
                  ),
                  if (i != state.sets.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
              if (state.sets.isNotEmpty) const SizedBox(height: AppSpacing.xl2),
            ],
          ),
        ),
      ),
    );
  }

  void _openAiSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: const _AiQuizSheet(),
      ),
    );
  }
}

class _QuizHero extends StatelessWidget {
  const _QuizHero();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppPill(label: 'Sharpen your memory', icon: Icons.bolt_rounded),
          const SizedBox(height: AppSpacing.md),
          GradientText(
            'Take a quick quiz',
            style: AppTypography.headingMd,
            gradient: AppColors.headlineGradient,
          ),
          const SizedBox(height: 4),
          Text(
            'Test what you learned with AI-generated questions tuned to your study material.',
            style:
                AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _QuestionSetTile extends ConsumerWidget {
  const _QuestionSetTile({required this.set, required this.isDeleting});

  final QuestionSetSummary set;
  final bool isDeleting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const accent = AppColors.indigo400;
    final tile = GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: isDeleting || set.questionsCount == 0
          ? null
          : () => context.push('/quiz/${set.setId}/play'),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              color: accent.withValues(alpha: 0.12),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.quiz_rounded, color: accent, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(set.title,
                    style: AppTypography.titleLg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  isDeleting
                      ? 'Deleting…'
                      : '${set.questionsCount} ${set.questionsCount == 1 ? 'question' : 'questions'}'
                          '${set.description != null && set.description!.isNotEmpty ? ' · ${set.description}' : ''}',
                  style: AppTypography.captionMd.copyWith(
                      color: isDeleting
                          ? AppColors.warning
                          : AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: 'Set actions',
            onPressed: isDeleting
                ? null
                : () => _openMenu(context, ref),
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
    final action = await showModalBottomSheet<_QuizSetMenuAction>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _QuizSetMenuSheet(set: set),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case _QuizSetMenuAction.play:
        if (set.questionsCount > 0) {
          context.push('/quiz/${set.setId}/play');
        }
        break;
      case _QuizSetMenuAction.delete:
        await _confirmAndDelete(context, ref);
        break;
    }
  }

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete question set?', style: AppTypography.titleLg),
        content: Text(
          'This will permanently delete "${set.title}" along with its '
          '${set.questionsCount} ${set.questionsCount == 1 ? 'question' : 'questions'}. '
          'This cannot be undone.',
          style: AppTypography.bodyMd
              .copyWith(color: AppColors.textSecondary),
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

    final ok =
        await ref.read(quizListControllerProvider.notifier).deleteSet(set);
    if (!context.mounted) return;
    if (ok) {
      _snack(context,
          message: 'Deleted "${set.title}".', isError: false);
    } else {
      final err = ref.read(quizListControllerProvider).error;
      _snack(context,
          message: err ?? 'Could not delete the set.', isError: true);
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

enum _QuizSetMenuAction { play, delete }

class _QuizSetMenuSheet extends StatelessWidget {
  const _QuizSetMenuSheet({required this.set});

  final QuestionSetSummary set;

  @override
  Widget build(BuildContext context) {
    final canPlay = set.questionsCount > 0;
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
                  child: const Icon(Icons.quiz_rounded,
                      color: AppColors.indigo300, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(set.title,
                          style: AppTypography.titleMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        '${set.questionsCount} ${set.questionsCount == 1 ? 'question' : 'questions'}',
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
              leading: const Icon(Icons.play_arrow_rounded,
                  color: AppColors.indigo300, size: 20),
              title: Text('Start quiz',
                  style: AppTypography.bodyMd.copyWith(
                    color: canPlay
                        ? AppColors.textPrimary
                        : AppColors.textDisabled,
                  )),
              subtitle: canPlay
                  ? null
                  : Text(
                      'This set has no questions yet.',
                      style: AppTypography.captionMd
                          .copyWith(color: AppColors.textMuted),
                    ),
              onTap: canPlay
                  ? () => Navigator.of(context).pop(_QuizSetMenuAction.play)
                  : null,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_outline,
                  color: AppColors.error, size: 20),
              title: Text('Delete set',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.error)),
              subtitle: Text(
                'Removes this set and its questions permanently.',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.textMuted),
              ),
              onTap: () =>
                  Navigator.of(context).pop(_QuizSetMenuAction.delete),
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
              Text('Could not load sets',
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

/// Bottom sheet that captures everything the `/agents/mcq` endpoint needs:
/// PDFs, count, title, description. Then triggers generation, surfaces
/// progress + errors, and announces success.
class _AiQuizSheet extends ConsumerStatefulWidget {
  const _AiQuizSheet();

  @override
  ConsumerState<_AiQuizSheet> createState() => _AiQuizSheetState();
}

class _AiQuizSheetState extends ConsumerState<_AiQuizSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _countController = TextEditingController(text: '10');
  List<PlatformFile> _devicePicked = const [];
  List<UploadedFile> _libraryPicked = const [];
  bool _resolvingLibrary = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _countController.dispose();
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
    final num = int.tryParse(_countController.text.trim()) ?? 0;

    final files = <({String filename, List<int> bytes})>[
      for (final f in _devicePicked)
        if (f.bytes != null) (filename: f.name, bytes: f.bytes!),
    ];

    if (_libraryPicked.isNotEmpty) {
      setState(() => _resolvingLibrary = true);
      try {
        final filesNotifier = ref.read(filesControllerProvider.notifier);
        for (final f in _libraryPicked) {
          // Re-download the previously uploaded PDF and feed it back into
          // the multipart endpoint. This is a workaround for the backend
          // not exposing a `document_id` parameter on `/agents/*` —
          // see chat summary at end of this turn.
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

    final controller = ref.read(quizGenerationControllerProvider.notifier);
    final result = await controller.generate(
      files: files,
      numQuestions: num,
      setTitle: _titleController.text.trim(),
      setDescription: _descController.text.trim().isEmpty
          ? null
          : _descController.text.trim(),
    );

    if (!mounted) return;
    final genState = ref.read(quizGenerationControllerProvider);
    if (result != null) {
      Navigator.of(context).pop();
      _snack(
        'Generated ${result.questionsCreated} questions for "${result.setTitle}".',
      );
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
    final genState = ref.watch(quizGenerationControllerProvider);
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
                'AI Quiz Generator',
                style: AppTypography.headingSm,
                gradient: AppColors.headlineGradient,
              ),
              const SizedBox(height: 4),
              Text(
                "Pick PDFs and we'll write the questions.",
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.textSecondary),
              ),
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
                label: 'Set title',
                hint: 'e.g. Operating Systems · Midterm',
                controller: _titleController,
                enabled: !isBusy,
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Title is required.';
                  if (s.length > 200) return 'Title must be ≤ 200 chars.';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Description (optional)',
                hint: 'Short note to help you remember the source',
                controller: _descController,
                enabled: !isBusy,
                validator: (v) {
                  if ((v ?? '').length > 1000) {
                    return 'Description must be ≤ 1000 chars.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Number of questions',
                hint: '10',
                controller: _countController,
                keyboardType: TextInputType.number,
                enabled: !isBusy,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null) return 'Enter a number between 1 and 100.';
                  if (n < 1 || n > 100) return 'Must be between 1 and 100.';
                  return null;
                },
              ),
              if (genState.error != null) ...[
                const SizedBox(height: 12),
                _InlineError(message: genState.error!),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: isBusy ? 'Generating…' : 'Generate quiz',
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
                Text(title, style: AppTypography.titleMd),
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
