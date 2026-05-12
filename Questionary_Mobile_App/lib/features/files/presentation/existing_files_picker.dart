import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../data/file_models.dart';
import '../providers/files_provider.dart';

/// Reusable bottom sheet that lets the user pick one or more PDFs they
/// already uploaded.
///
/// Returns the selected [UploadedFile]s when the user taps "Done", or
/// `null` if the sheet was dismissed.
///
/// Used by the AI generation sheets in Quiz / Flashcards / Summaries so the
/// user can pick from their existing knowledge base instead of re-picking
/// from device storage every time.
class ExistingFilesPicker extends ConsumerStatefulWidget {
  const ExistingFilesPicker({
    super.key,
    this.allowMultiple = true,
    this.maxSelection,
    this.title = 'Select from My Files',
  });

  final bool allowMultiple;
  final int? maxSelection;
  final String title;

  static Future<List<UploadedFile>?> show(
    BuildContext context, {
    bool allowMultiple = true,
    int? maxSelection,
    String title = 'Select from My Files',
  }) {
    return showModalBottomSheet<List<UploadedFile>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ExistingFilesPicker(
        allowMultiple: allowMultiple,
        maxSelection: maxSelection,
        title: title,
      ),
    );
  }

  @override
  ConsumerState<ExistingFilesPicker> createState() =>
      _ExistingFilesPickerState();
}

class _ExistingFilesPickerState extends ConsumerState<ExistingFilesPicker> {
  final Set<String> _selectedIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(filesControllerProvider);
    final files = state.files;
    final viewportHeight = MediaQuery.of(context).size.height;

    return SizedBox(
      height: viewportHeight * 0.78,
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
                Text(widget.title, style: AppTypography.titleLg),
                const Spacer(),
                if (_selectedIds.isNotEmpty)
                  Text(
                    '${_selectedIds.length} selected',
                    style: AppTypography.captionMd
                        .copyWith(color: AppColors.indigo300),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              widget.allowMultiple
                  ? 'Pick one or more PDFs you already uploaded.'
                  : 'Pick a PDF you already uploaded.',
              style: AppTypography.bodySm
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _buildBody(state, files),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                      label: _selectedIds.isEmpty
                          ? 'Select files'
                          : 'Use ${_selectedIds.length} file${_selectedIds.length == 1 ? '' : 's'}',
                      icon: Icons.check_rounded,
                      size: PrimaryButtonSize.md,
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(
                                files
                                    .where((f) =>
                                        _selectedIds.contains(f.fileId))
                                    .toList(growable: false),
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(FilesListState state, List<UploadedFile> files) {
    if (state.isLoading && files.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: LoadingView(message: 'Loading your files…'),
      );
    }
    if (state.error != null && files.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
        child: GlassCard(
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
                  Text('Could not load files',
                      style: AppTypography.titleMd
                          .copyWith(color: AppColors.error)),
                ],
              ),
              const SizedBox(height: 6),
              Text(state.error!,
                  style: AppTypography.bodySm
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                size: PrimaryButtonSize.md,
                expand: false,
                onPressed: () => ref
                    .read(filesControllerProvider.notifier)
                    .refresh(),
              ),
            ],
          ),
        ),
      );
    }
    if (files.isEmpty) {
      return const EmptyState(
        icon: Icons.folder_open_rounded,
        title: 'No files yet',
        message:
            'Upload a PDF in the Files tab first, then come back here to use it.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      itemCount: files.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, i) {
        final f = files[i];
        final selected = _selectedIds.contains(f.fileId);
        return _ExistingFileRow(
          file: f,
          selected: selected,
          allowMultiple: widget.allowMultiple,
          onTap: () => _toggle(f),
        );
      },
    );
  }

  void _toggle(UploadedFile file) {
    setState(() {
      if (widget.allowMultiple) {
        if (_selectedIds.contains(file.fileId)) {
          _selectedIds.remove(file.fileId);
        } else {
          if (widget.maxSelection != null &&
              _selectedIds.length >= widget.maxSelection!) {
            // Replace the oldest selection.
            _selectedIds.remove(_selectedIds.first);
          }
          _selectedIds.add(file.fileId);
        }
      } else {
        _selectedIds
          ..clear()
          ..add(file.fileId);
      }
    });
  }
}

class _ExistingFileRow extends StatelessWidget {
  const _ExistingFileRow({
    required this.file,
    required this.selected,
    required this.allowMultiple,
    required this.onTap,
  });

  final UploadedFile file;
  final bool selected;
  final bool allowMultiple;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: selected ? AppColors.indigo400 : null,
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
            child: const Icon(Icons.picture_as_pdf_rounded,
                color: AppColors.indigo300, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(file.filename,
                    style: AppTypography.titleMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(file.formatMeta(),
                    style: AppTypography.captionMd
                        .copyWith(color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          allowMultiple
              ? Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? AppColors.indigo300
                      : AppColors.textMuted,
                )
              : Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? AppColors.indigo300
                      : AppColors.textMuted,
                ),
        ],
      ),
    );
  }
}
