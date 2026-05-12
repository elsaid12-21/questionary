import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/gradient_text.dart';
import '../../core/widgets/name_input_dialog.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../shell/app_top_bar.dart';
import 'data/file_models.dart';
import 'providers/files_provider.dart';

class FilesPage extends ConsumerStatefulWidget {
  const FilesPage({super.key});

  @override
  ConsumerState<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends ConsumerState<FilesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushSuccessFlag();
    });
  }

  void _flushSuccessFlag() {
    final last = ref.read(filesControllerProvider).lastUploadedFilename;
    if (last != null) {
      // Already shown by a previous build cycle — clear the flag.
      ref.read(filesControllerProvider.notifier).clearLastUploadFlag();
    }
  }

  Future<void> _pickAndUpload() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      _showError('Could not read the selected file.');
      return;
    }

    final result = await ref.read(filesControllerProvider.notifier).upload(
          bytes: bytes,
          filename: file.name,
          folderPath: ref.read(filesControllerProvider).currentFolderPath,
        );
    if (!mounted) return;
    if (result != null) {
      _showSuccess('Uploaded ${result.filename}');
      ref.read(filesControllerProvider.notifier).clearLastUploadFlag();
    } else {
      final err = ref.read(filesControllerProvider).error;
      if (err != null) _showError(err);
    }
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.surface,
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppColors.surface,
      ),
    );
  }

  Future<void> _createFolder() async {
    final name = await NameInputDialog.show(
      context,
      title: 'New folder',
      fieldLabel: 'Folder name',
      hint: 'e.g. Biology',
      confirmLabel: 'Create',
      description:
          "We'll add a folder under your current location. It becomes permanent once you upload a PDF into it.",
    );
    if (name == null || name.isEmpty || !mounted) return;

    final created = await ref
        .read(filesControllerProvider.notifier)
        .createPendingFolder(name);
    if (!mounted) return;
    if (created != null) {
      _showSuccess('Created folder "$name"');
      await ref.read(filesControllerProvider.notifier).openFolder(created);
    } else {
      _showError('That folder already exists or the name is invalid.');
    }
  }

  Future<void> _openFolderMenu(_FolderSummary folder) async {
    final action = await showModalBottomSheet<_FolderMenuAction>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _FolderMenuSheet(folder: folder),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _FolderMenuAction.open:
        await ref
            .read(filesControllerProvider.notifier)
            .openFolder(folder.path);
        break;
      case _FolderMenuAction.rename:
        await _renameFolder(folder);
        break;
      case _FolderMenuAction.delete:
        await _deleteFolder(folder);
        break;
    }
  }

  Future<void> _renameFolder(_FolderSummary folder) async {
    final newName = await NameInputDialog.show(
      context,
      title: 'Rename folder',
      fieldLabel: 'New name',
      initialValue: folder.name,
      confirmLabel: 'Rename',
    );
    if (newName == null || newName.isEmpty || !mounted) return;
    if (newName == folder.name) return;

    final ok = await ref
        .read(filesControllerProvider.notifier)
        .renameFolder(oldPath: folder.path, newName: newName);
    if (!mounted) return;
    if (ok) {
      _showSuccess('Renamed to "$newName"');
    } else {
      final err = ref.read(filesControllerProvider).error;
      _showError(err ?? 'Could not rename the folder.');
    }
  }

  Future<void> _deleteFolder(_FolderSummary folder) async {
    final hasFiles = folder.count > 0;
    final action = await showDialog<_FolderDeleteChoice>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Delete folder?', style: AppTypography.titleLg),
        content: Text(
          hasFiles
              ? 'Folder "${folder.name}" contains ${folder.count} ${folder.count == 1 ? 'file' : 'files'}.\n\nMove them to the parent folder, or delete them too?'
              : 'Folder "${folder.name}" is empty. Remove it?',
          style:
              AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(null),
            child: Text('Cancel',
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.textSecondary)),
          ),
          if (hasFiles)
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogCtx).pop(_FolderDeleteChoice.moveFiles),
              child: const Text('Move files & delete folder'),
            ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogCtx).pop(_FolderDeleteChoice.deleteAll),
            child: Text(
              hasFiles ? 'Delete folder & files' : 'Delete folder',
              style: AppTypography.bodyMd.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;

    final ok = await ref.read(filesControllerProvider.notifier).deleteFolder(
          folder.path,
          deleteFiles: action == _FolderDeleteChoice.deleteAll,
        );
    if (!mounted) return;
    if (ok) {
      _showSuccess(action == _FolderDeleteChoice.deleteAll
          ? 'Deleted "${folder.name}" and its files'
          : 'Removed folder "${folder.name}"');
    } else {
      final err = ref.read(filesControllerProvider).error;
      _showError(err ?? 'Could not delete the folder.');
    }
  }

  Future<void> _openFileMenu(UploadedFile file) async {
    final action = await showModalBottomSheet<_FileMenuAction>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => _FileMenuSheet(file: file),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case _FileMenuAction.delete:
        await _confirmAndDelete(file);
        break;
    }
  }

  Future<void> _confirmAndDelete(UploadedFile file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete file?', style: AppTypography.titleLg),
        content: Text(
          'This will remove "${file.filename}" from your files and from the AI knowledge base. This cannot be undone.',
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
                style: AppTypography.bodyMd
                    .copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final ok = await ref
        .read(filesControllerProvider.notifier)
        .deleteFile(file);
    if (!mounted) return;
    if (ok) {
      _showSuccess('Deleted ${file.filename}');
    } else {
      final err = ref.read(filesControllerProvider).error;
      _showError(err ?? 'Could not delete the file.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(filesControllerProvider);

    final folders = _foldersFor(
      state.folderPaths,
      state.allFiles,
      state.currentFolderPath,
      state.pendingFolderPaths,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const AppTopBar(title: 'My Files'),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(filesControllerProvider.notifier).refresh(),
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
              _UploadHero(
                isUploading: state.isUploading,
                progress: state.uploadProgress,
                onUpload: _pickAndUpload,
              ).animate().fadeIn(duration: 400.ms),
              const SizedBox(height: AppSpacing.xl2),
              _FolderBreadcrumb(
                currentFolderPath: state.currentFolderPath,
                isRoot: state.isRoot,
                onRoot: () => ref
                    .read(filesControllerProvider.notifier)
                    .openFolder('/'),
                onBack: () => ref
                    .read(filesControllerProvider.notifier)
                    .goToParentFolder(),
                onNewFolder: _createFolder,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (folders.isNotEmpty) ...[
                SectionHeader(
                  title: state.isRoot ? 'Folders' : 'Subfolders',
                  subtitle: '${folders.length} ${folders.length == 1 ? 'folder' : 'folders'}',
                ),
                SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (_, i) => _FolderChip(
                      folder: folders[i],
                      isInFlight: state.isFolderInFlight(folders[i].path),
                      onTap: () => ref
                          .read(filesControllerProvider.notifier)
                          .openFolder(folders[i].path),
                      onMenu: () => _openFolderMenu(folders[i]),
                    ),
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.md),
                    itemCount: folders.length,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl2),
              ],
              SectionHeader(
                title: state.isRoot ? 'Recent uploads' : 'Files in folder',
                subtitle: state.isLoading
                    ? 'Loading…'
                    : '${state.files.length} ${state.files.length == 1 ? 'file' : 'files'}',
              ),
              if (state.isLoading && state.files.isEmpty && folders.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: LoadingView(message: 'Loading folder…'),
                )
              else if (state.error != null &&
                  state.files.isEmpty &&
                  folders.isEmpty)
                _ErrorBanner(
                  message: state.error!,
                  onRetry: () => ref
                      .read(filesControllerProvider.notifier)
                      .refresh(),
                )
              else if (state.files.isEmpty && folders.isEmpty)
                EmptyState(
                  icon: state.isRoot
                      ? Icons.cloud_upload_outlined
                      : Icons.folder_open_rounded,
                  title: state.isRoot ? 'No files yet' : 'Folder is empty',
                  message: state.isRoot
                      ? 'Upload your first PDF and Questionary will index it for AI quizzes, flashcards, and summaries.'
                      : 'There are no PDFs or subfolders here yet. Upload a PDF to this folder or go back.',
                  action: PrimaryButton(
                    label: 'Upload PDF',
                    icon: Icons.cloud_upload_outlined,
                    size: PrimaryButtonSize.md,
                    expand: false,
                    isLoading: state.isUploading,
                    onPressed: state.isUploading ? null : _pickAndUpload,
                  ),
                )
              else if (state.files.isNotEmpty)
                for (var i = 0; i < state.files.length; i++) ...[
                  _FileTile(
                    file: state.files[i],
                    isDeleting: state.isDeleting(state.files[i].fileId),
                    onMenuTap: () => _openFileMenu(state.files[i]),
                  ),
                  if (i != state.files.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
            ],
          ),
        ),
      ),
    );
  }

  List<_FolderSummary> _foldersFor(
    List<String> folderPaths,
    List<UploadedFile> files,
    String currentFolder,
    Set<String> pending,
  ) {
    const palette = [
      AppColors.purple400,
      AppColors.indigo400,
      AppColors.warning,
      AppColors.success,
    ];
    final normalisedCurrent = _normaliseFolder(currentFolder);
    final childPaths = <String>{};

    for (final raw in folderPaths) {
      final folder = _normaliseFolder(raw);
      if (folder == normalisedCurrent) continue;
      final child = _directChildOf(folder, normalisedCurrent);
      if (child != null) childPaths.add(child);
    }
    for (final file in files) {
      final folder = _normaliseFolder(file.folderPath);
      final child = _directChildOf(folder, normalisedCurrent);
      if (child != null) childPaths.add(child);
    }
    for (final raw in pending) {
      final folder = _normaliseFolder(raw);
      final child = _directChildOf(folder, normalisedCurrent);
      if (child != null) childPaths.add(child);
    }

    final paths = childPaths.toList()..sort();
    return [
      for (var i = 0; i < paths.length; i++)
        _FolderSummary(
          path: paths[i],
          name: _formatFolderName(paths[i]),
          count: _countFilesUnder(paths[i], files),
          color: palette[i % palette.length],
          isPending: pending.contains(paths[i]) &&
              !files.any((f) =>
                  _normaliseFolder(f.folderPath) == paths[i] ||
                  _normaliseFolder(f.folderPath).startsWith('${paths[i]}/')),
        ),
    ];
  }

  static String _normaliseFolder(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '/';
    final noTrailing = trimmed.endsWith('/') && trimmed.length > 1
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    return noTrailing.startsWith('/') ? noTrailing : '/$noTrailing';
  }

  static String? _directChildOf(String candidate, String parent) {
    if (candidate == parent) return null;
    final prefix = parent == '/' ? '/' : '$parent/';
    if (!candidate.startsWith(prefix)) return null;
    final rest = candidate.substring(prefix.length);
    if (rest.isEmpty || rest.contains('/')) return null;
    return candidate;
  }

  static int _countFilesUnder(String folderPath, List<UploadedFile> files) {
    final normalised = _normaliseFolder(folderPath);
    return files.where((file) {
      final path = _normaliseFolder(file.folderPath);
      return path == normalised || path.startsWith('$normalised/');
    }).length;
  }

  static String _formatFolderName(String path) {
    if (path.isEmpty || path == '/') return 'Root';
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return 'Root';
    final last = segments.last;
    return last.isEmpty ? 'Root' : '${last[0].toUpperCase()}${last.substring(1)}';
  }
}

class _FolderBreadcrumb extends StatelessWidget {
  const _FolderBreadcrumb({
    required this.currentFolderPath,
    required this.isRoot,
    required this.onRoot,
    required this.onBack,
    required this.onNewFolder,
  });

  final String currentFolderPath;
  final bool isRoot;
  final VoidCallback onRoot;
  final VoidCallback onBack;
  final VoidCallback onNewFolder;

  @override
  Widget build(BuildContext context) {
    final label = isRoot
        ? 'Root'
        : currentFolderPath
            .split('/')
            .where((part) => part.isNotEmpty)
            .join(' / ');

    return GlassCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: isRoot ? 'Root folder' : 'Back to parent folder',
            onPressed: isRoot ? null : onBack,
            icon: Icon(
              isRoot
                  ? Icons.home_rounded
                  : Icons.arrow_back_ios_new_rounded,
              color: isRoot ? AppColors.textMuted : AppColors.textPrimary,
              size: 18,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Browsing',
                  style: AppTypography.captionSm
                      .copyWith(color: AppColors.textMuted),
                ),
                Text(
                  label,
                  style: AppTypography.titleMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (!isRoot)
            TextButton.icon(
              onPressed: onRoot,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.indigo300,
              ),
              icon: const Icon(Icons.home_outlined, size: 16),
              label: const Text('Root'),
            ),
          IconButton(
            tooltip: 'New folder',
            onPressed: onNewFolder,
            icon: const Icon(
              Icons.create_new_folder_outlined,
              color: AppColors.indigo300,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadHero extends StatelessWidget {
  const _UploadHero({
    required this.isUploading,
    required this.progress,
    required this.onUpload,
  });

  final bool isUploading;
  final double progress;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppPill(label: 'Knowledge base', icon: Icons.folder_rounded),
          const SizedBox(height: AppSpacing.md),
          GradientText(
            'Upload a PDF',
            style: AppTypography.headingMd,
            gradient: AppColors.headlineGradient,
          ),
          const SizedBox(height: 4),
          Text(
            'Add a lecture or chapter and Questionary will turn it into quizzes, flashcards, and summaries.',
            style:
                AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: isUploading ? 'Uploading…' : 'Upload PDF',
                  icon: Icons.cloud_upload_outlined,
                  size: PrimaryButtonSize.md,
                  isLoading: isUploading,
                  onPressed: isUploading ? null : onUpload,
                ),
              ),
            ],
          ),
          if (isUploading) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 4,
                child: LinearProgressIndicator(
                  value: progress > 0 ? progress.clamp(0.0, 1.0) : null,
                  backgroundColor: AppColors.whiteAlpha08,
                  valueColor: const AlwaysStoppedAnimation(
                    AppColors.indigo400,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FolderSummary {
  const _FolderSummary({
    required this.path,
    required this.name,
    required this.count,
    required this.color,
    required this.isPending,
  });

  final String path;
  final String name;
  final int count;
  final Color color;

  /// Folder exists locally only (no files have been uploaded into it yet).
  final bool isPending;
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    required this.folder,
    required this.isInFlight,
    required this.onTap,
    required this.onMenu,
  });

  final _FolderSummary folder;
  final bool isInFlight;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final tile = GlassCard(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.md),
      onTap: isInFlight ? null : onTap,
      child: SizedBox(
        width: 160,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: folder.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(
                        color: folder.color.withValues(alpha: 0.35)),
                  ),
                  alignment: Alignment.center,
                  child:
                      Icon(Icons.folder_rounded, color: folder.color, size: 18),
                ),
                if (isInFlight)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.indigo300,
                    ),
                  )
                else
                  InkWell(
                    onTap: onMenu,
                    customBorder: const CircleBorder(),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.more_vert_rounded,
                          color: AppColors.textMuted, size: 18),
                    ),
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(folder.name,
                    style: AppTypography.titleMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  isInFlight
                      ? 'Working…'
                      : (folder.count == 0 && folder.isPending
                          ? 'New · empty'
                          : '${folder.count} ${folder.count == 1 ? 'file' : 'files'}'),
                  style: AppTypography.captionMd
                      .copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return Opacity(
      opacity: isInFlight ? 0.6 : 1,
      child: GestureDetector(
        onLongPress: isInFlight ? null : onMenu,
        child: tile,
      ),
    );
  }
}

enum _FolderMenuAction { open, rename, delete }

enum _FolderDeleteChoice { moveFiles, deleteAll }

class _FolderMenuSheet extends StatelessWidget {
  const _FolderMenuSheet({required this.folder});

  final _FolderSummary folder;

  @override
  Widget build(BuildContext context) {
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
                    color: folder.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(
                        color: folder.color.withValues(alpha: 0.35)),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.folder_rounded,
                      color: folder.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(folder.name,
                          style: AppTypography.titleMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        '${folder.count} ${folder.count == 1 ? 'file' : 'files'}',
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
              leading: const Icon(Icons.folder_open_outlined,
                  color: AppColors.indigo300),
              title: Text('Open folder', style: AppTypography.bodyMd),
              onTap: () =>
                  Navigator.of(context).pop(_FolderMenuAction.open),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.drive_file_rename_outline_rounded,
                  color: AppColors.indigo300),
              title: Text('Rename folder', style: AppTypography.bodyMd),
              onTap: () =>
                  Navigator.of(context).pop(_FolderMenuAction.rename),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_outline,
                  color: AppColors.error),
              title: Text('Delete folder',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.error)),
              subtitle: Text(
                folder.count == 0
                    ? 'Empty folder — safe to remove.'
                    : 'You can move files to the parent or delete them too.',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.textMuted),
              ),
              onTap: () =>
                  Navigator.of(context).pop(_FolderMenuAction.delete),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.file,
    required this.isDeleting,
    required this.onMenuTap,
  });

  final UploadedFile file;
  final bool isDeleting;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final tile = GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: isDeleting ? null : onMenuTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.sm),
              color: AppColors.indigoAlpha10,
              border: Border.all(color: AppColors.indigoAlpha25),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.picture_as_pdf_rounded,
                color: AppColors.indigo300, size: 22),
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
                Row(
                  children: [
                    Icon(
                      isDeleting
                          ? Icons.delete_outline
                          : Icons.check_circle_rounded,
                      size: 12,
                      color: isDeleting
                          ? AppColors.warning
                          : AppColors.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isDeleting ? 'Deleting…' : 'Ready',
                      style: AppTypography.captionSm.copyWith(
                          color: isDeleting
                              ? AppColors.warning
                              : AppColors.success),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('· ${file.formatMeta()}',
                          style: AppTypography.captionSm
                              .copyWith(color: AppColors.textMuted),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: isDeleting ? null : onMenuTap,
            tooltip: 'File actions',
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

    return Opacity(opacity: isDeleting ? 0.6 : 1, child: tile);
  }
}

enum _FileMenuAction { delete }

class _FileMenuSheet extends StatelessWidget {
  const _FileMenuSheet({required this.file});

  final UploadedFile file;

  @override
  Widget build(BuildContext context) {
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
                  child: const Icon(Icons.picture_as_pdf_rounded,
                      color: AppColors.indigo300, size: 20),
                ),
                const SizedBox(width: 12),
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
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: AppColors.borderSubtle, height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_outline,
                  color: AppColors.error, size: 20),
              title: Text('Delete file',
                  style: AppTypography.bodyMd
                      .copyWith(color: AppColors.error)),
              subtitle: Text(
                'Removes from your files and the AI knowledge base.',
                style: AppTypography.captionMd
                    .copyWith(color: AppColors.textMuted),
              ),
              onTap: () =>
                  Navigator.of(context).pop(_FileMenuAction.delete),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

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
              Text('Could not load files',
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
