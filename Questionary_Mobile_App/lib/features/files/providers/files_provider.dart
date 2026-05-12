import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/preferences/preferences_provider.dart';
import '../../../core/services/activity_log.dart';
import '../data/file_models.dart';
import '../data/files_api.dart';

final filesApiProvider = Provider<FilesApi>((ref) {
  return FilesApi(ref.watch(dioProvider));
});

class FilesListState {
  const FilesListState({
    this.files = const [],
    this.allFiles = const [],
    this.folderPaths = const ['/'],
    this.pendingFolderPaths = const {},
    this.currentFolderPath = '/',
    this.isLoading = false,
    this.error,
    this.isUploading = false,
    this.uploadProgress = 0,
    this.lastUploadedFilename,
    this.deletingIds = const {},
    this.foldersInFlight = const {},
  });

  /// Files in the currently opened folder.
  final List<UploadedFile> files;

  /// Snapshot of all known files. Used to derive folder chips/subfolders
  /// without needing a dedicated tree endpoint.
  final List<UploadedFile> allFiles;

  /// All known logical folder paths from `GET /files/folders`, plus pending
  /// (locally-created) folders that haven't yet received a file.
  final List<String> folderPaths;

  /// Locally-created folders that the server doesn't know about yet
  /// (folders with no files). Persisted to SharedPreferences so they
  /// survive restarts.
  final Set<String> pendingFolderPaths;

  /// Currently opened logical folder path.
  final String currentFolderPath;

  final bool isLoading;
  final String? error;

  /// True while a single-file upload is in flight.
  final bool isUploading;

  /// Bytes sent / total bytes — `0` when total is unknown.
  final double uploadProgress;

  /// Filename of the most recent successful upload (used to drive the
  /// "Uploaded X" success snackbar in the UI).
  final String? lastUploadedFilename;

  /// File IDs currently being deleted. The UI dims those rows.
  final Set<String> deletingIds;

  /// Folder paths currently being mutated (rename / delete).
  final Set<String> foldersInFlight;

  bool isDeleting(String fileId) => deletingIds.contains(fileId);
  bool isFolderInFlight(String path) => foldersInFlight.contains(path);

  bool get isRoot => currentFolderPath == '/';

  FilesListState copyWith({
    List<UploadedFile>? files,
    List<UploadedFile>? allFiles,
    List<String>? folderPaths,
    Set<String>? pendingFolderPaths,
    String? currentFolderPath,
    bool? isLoading,
    String? error,
    bool? isUploading,
    double? uploadProgress,
    String? lastUploadedFilename,
    Set<String>? deletingIds,
    Set<String>? foldersInFlight,
    bool clearError = false,
    bool clearLastUpload = false,
  }) {
    return FilesListState(
      files: files ?? this.files,
      allFiles: allFiles ?? this.allFiles,
      folderPaths: folderPaths ?? this.folderPaths,
      pendingFolderPaths: pendingFolderPaths ?? this.pendingFolderPaths,
      currentFolderPath: currentFolderPath ?? this.currentFolderPath,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      isUploading: isUploading ?? this.isUploading,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      lastUploadedFilename: clearLastUpload
          ? null
          : (lastUploadedFilename ?? this.lastUploadedFilename),
      deletingIds: deletingIds ?? this.deletingIds,
      foldersInFlight: foldersInFlight ?? this.foldersInFlight,
    );
  }
}

class FilesController extends StateNotifier<FilesListState> {
  FilesController(this._ref) : super(const FilesListState()) {
    _restorePendingFolders();
    refresh();
  }

  final Ref _ref;

  static const _kPendingFoldersKey = 'files.pendingFolders';

  FilesApi get _api => _ref.read(filesApiProvider);
  ActivityController get _activity =>
      _ref.read(activityControllerProvider.notifier);
  SharedPreferences get _prefs => _ref.read(sharedPreferencesProvider);

  void _restorePendingFolders() {
    final raw = _prefs.getString(_kPendingFoldersKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final pending = <String>{
          for (final item in decoded)
            if (item is String) _normaliseFolder(item),
        };
        state = state.copyWith(
          pendingFolderPaths: pending,
          folderPaths: _mergeFolderPaths(
            state.folderPaths,
            state.allFiles,
            pending,
          ),
        );
      }
    } catch (e) {
      developer.log('files/restore-pending failed: $e', name: 'Files');
    }
  }

  Future<void> _persistPendingFolders(Set<String> pending) async {
    final filtered = pending.where((p) => p != '/').toList(growable: false);
    if (filtered.isEmpty) {
      await _prefs.remove(_kPendingFoldersKey);
    } else {
      await _prefs.setString(_kPendingFoldersKey, jsonEncode(filtered));
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final allRes = await _api.listFiles();
      final folderRes = await _api.listFolders();
      final currentRes = await _api.listFiles(
        folderPath: state.currentFolderPath,
      );
      // Drop pending folders that the server now knows about (a file was
      // uploaded into them).
      final serverFolders = {
        for (final f in folderRes.folders) _normaliseFolder(f),
        for (final file in allRes.files) _normaliseFolder(file.folderPath),
      };
      final remainingPending = state.pendingFolderPaths
          .where((p) => !serverFolders.contains(p))
          .toSet();
      if (remainingPending.length != state.pendingFolderPaths.length) {
        await _persistPendingFolders(remainingPending);
      }
      state = state.copyWith(
        files: currentRes.files,
        allFiles: allRes.files,
        pendingFolderPaths: remainingPending,
        folderPaths: _mergeFolderPaths(
          folderRes.folders,
          allRes.files,
          remainingPending,
        ),
        isLoading: false,
      );
    } on ApiException catch (e) {
      developer.log('files/refresh failed: ${e.message}', name: 'Files');
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('files/refresh failed: $msg', name: 'Files');
      state = state.copyWith(
        isLoading: false,
        error: msg,
      );
    }
  }

  /// Opens a logical folder and loads its direct file contents through
  /// `GET /files?folder_path=...`.
  Future<void> openFolder(String folderPath) async {
    final normalised = _normaliseFolder(folderPath);
    state = state.copyWith(
      currentFolderPath: normalised,
      files: const [],
      isLoading: true,
      clearError: true,
    );
    try {
      final res = await _api.listFiles(folderPath: normalised);
      state = state.copyWith(files: res.files, isLoading: false);
    } on ApiException catch (e) {
      developer.log(
        'files/open-folder failed: folder=$normalised error=${e.message}',
        name: 'Files',
      );
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log(
        'files/open-folder failed: folder=$normalised error=$msg',
        name: 'Files',
      );
      state = state.copyWith(isLoading: false, error: msg);
    }
  }

  Future<void> goToParentFolder() {
    final current = state.currentFolderPath;
    if (current == '/') return Future<void>.value();
    final segments = current.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.length <= 1) return openFolder('/');
    return openFolder('/${segments.take(segments.length - 1).join('/')}');
  }

  /// Adds a logically-named, locally-tracked folder under the current
  /// folder. The folder shows up as a chip immediately. Once a file is
  /// uploaded into it, the server knows about it on its own.
  ///
  /// Returns the absolute path of the new folder, or `null` if the name
  /// was invalid or already exists.
  Future<String?> createPendingFolder(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return null;
    if (name.contains('/')) return null;

    final base = state.currentFolderPath == '/'
        ? '/$name'
        : '${state.currentFolderPath}/$name';
    final normalised = _normaliseFolder(base);
    if (state.folderPaths.contains(normalised)) return null;

    final pending = {...state.pendingFolderPaths, normalised};
    await _persistPendingFolders(pending);
    state = state.copyWith(
      pendingFolderPaths: pending,
      folderPaths: _mergeFolderPaths(
        state.folderPaths,
        state.allFiles,
        pending,
      ),
    );
    await _activity.recordFolderCreated(name);
    return normalised;
  }

  /// Renames a folder by patching the `folder_path` of every file inside
  /// it (recursively). Pending folders are renamed locally only.
  Future<bool> renameFolder({
    required String oldPath,
    required String newName,
  }) async {
    final newPathLeaf = newName.trim();
    if (newPathLeaf.isEmpty || newPathLeaf.contains('/')) return false;

    final normalisedOld = _normaliseFolder(oldPath);
    if (normalisedOld == '/') return false;

    final parentSegments =
        normalisedOld.split('/').where((s) => s.isNotEmpty).toList();
    parentSegments.removeLast();
    final parent =
        parentSegments.isEmpty ? '' : '/${parentSegments.join('/')}';
    final normalisedNew = _normaliseFolder('$parent/$newPathLeaf');
    if (normalisedNew == normalisedOld) return false;

    if (state.folderPaths.contains(normalisedNew)) return false;

    state = state.copyWith(
      foldersInFlight: {...state.foldersInFlight, normalisedOld},
      clearError: true,
    );

    final affected = state.allFiles
        .where((f) {
          final p = _normaliseFolder(f.folderPath);
          return p == normalisedOld || p.startsWith('$normalisedOld/');
        })
        .toList(growable: false);

    try {
      for (final file in affected) {
        final from = _normaliseFolder(file.folderPath);
        final relative = from == normalisedOld
            ? ''
            : from.substring(normalisedOld.length);
        final to = _normaliseFolder('$normalisedNew$relative');
        await _api.moveFile(file.fileId, folderPath: to);
      }

      // Rebuild local state based on the rename.
      final updatedAll = state.allFiles.map((f) {
        final p = _normaliseFolder(f.folderPath);
        if (p == normalisedOld) {
          return f.copyWith(folderPath: normalisedNew);
        }
        if (p.startsWith('$normalisedOld/')) {
          final rel = p.substring(normalisedOld.length);
          return f.copyWith(folderPath: _normaliseFolder('$normalisedNew$rel'));
        }
        return f;
      }).toList(growable: false);

      final updatedPending = state.pendingFolderPaths
          .map((p) {
            if (p == normalisedOld) return normalisedNew;
            if (p.startsWith('$normalisedOld/')) {
              return _normaliseFolder(
                '$normalisedNew${p.substring(normalisedOld.length)}',
              );
            }
            return p;
          })
          .toSet();
      await _persistPendingFolders(updatedPending);

      final inFlight = {...state.foldersInFlight}..remove(normalisedOld);
      final newCurrent = state.currentFolderPath == normalisedOld
          ? normalisedNew
          : (state.currentFolderPath.startsWith('$normalisedOld/')
              ? _normaliseFolder(
                  '$normalisedNew${state.currentFolderPath.substring(normalisedOld.length)}',
                )
              : state.currentFolderPath);

      state = state.copyWith(
        allFiles: updatedAll,
        files: state.currentFolderPath == newCurrent
            ? state.files.map((f) {
                final p = _normaliseFolder(f.folderPath);
                if (p == normalisedOld) {
                  return f.copyWith(folderPath: normalisedNew);
                }
                return f;
              }).toList(growable: false)
            : state.files,
        currentFolderPath: newCurrent,
        pendingFolderPaths: updatedPending,
        folderPaths:
            _mergeFolderPaths([], updatedAll, updatedPending),
        foldersInFlight: inFlight,
      );

      await _activity.recordFolderRenamed(
        fromName: _leafName(normalisedOld),
        toName: newPathLeaf,
      );
      return true;
    } on ApiException catch (e) {
      developer.log('files/rename-folder failed: ${e.message}',
          name: 'Files');
      final inFlight = {...state.foldersInFlight}..remove(normalisedOld);
      state = state.copyWith(foldersInFlight: inFlight, error: e.message);
      return false;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('files/rename-folder failed: $msg', name: 'Files');
      final inFlight = {...state.foldersInFlight}..remove(normalisedOld);
      state = state.copyWith(foldersInFlight: inFlight, error: msg);
      return false;
    }
  }

  /// Deletes a folder. When [deleteFiles] is true, every file inside is
  /// removed via `DELETE /files/{id}`. Otherwise the files are moved to
  /// the parent folder via PATCH so nothing is lost.
  Future<bool> deleteFolder(
    String path, {
    required bool deleteFiles,
  }) async {
    final normalised = _normaliseFolder(path);
    if (normalised == '/') return false;

    state = state.copyWith(
      foldersInFlight: {...state.foldersInFlight, normalised},
      clearError: true,
    );

    final affected = state.allFiles
        .where((f) {
          final p = _normaliseFolder(f.folderPath);
          return p == normalised || p.startsWith('$normalised/');
        })
        .toList(growable: false);

    try {
      if (deleteFiles) {
        for (final file in affected) {
          await _api.deleteFile(file.fileId);
        }
      } else {
        // Move to parent (or root).
        final parts =
            normalised.split('/').where((s) => s.isNotEmpty).toList();
        parts.removeLast();
        final parent = parts.isEmpty ? '/' : '/${parts.join('/')}';
        for (final file in affected) {
          await _api.moveFile(file.fileId, folderPath: parent);
        }
      }

      final removedIds = affected.map((f) => f.fileId).toSet();
      List<UploadedFile> updatedAll;
      if (deleteFiles) {
        updatedAll = state.allFiles
            .where((f) => !removedIds.contains(f.fileId))
            .toList(growable: false);
      } else {
        final parts =
            normalised.split('/').where((s) => s.isNotEmpty).toList();
        parts.removeLast();
        final parent = parts.isEmpty ? '/' : '/${parts.join('/')}';
        updatedAll = state.allFiles.map((f) {
          if (removedIds.contains(f.fileId)) {
            return f.copyWith(folderPath: parent);
          }
          return f;
        }).toList(growable: false);
      }

      final updatedPending = state.pendingFolderPaths
          .where((p) => p != normalised && !p.startsWith('$normalised/'))
          .toSet();
      await _persistPendingFolders(updatedPending);

      final inFlight = {...state.foldersInFlight}..remove(normalised);

      // If we were inside the removed folder, jump to its parent (or root).
      String newCurrent = state.currentFolderPath;
      if (newCurrent == normalised || newCurrent.startsWith('$normalised/')) {
        final parts =
            normalised.split('/').where((s) => s.isNotEmpty).toList();
        parts.removeLast();
        newCurrent = parts.isEmpty ? '/' : '/${parts.join('/')}';
      }

      state = state.copyWith(
        allFiles: updatedAll,
        files: state.files
            .where((f) => !removedIds.contains(f.fileId))
            .toList(growable: false),
        pendingFolderPaths: updatedPending,
        folderPaths: _mergeFolderPaths([], updatedAll, updatedPending),
        currentFolderPath: newCurrent,
        foldersInFlight: inFlight,
      );

      await _activity.recordFolderDeleted(_leafName(normalised));
      return true;
    } on ApiException catch (e) {
      developer.log('files/delete-folder failed: ${e.message}',
          name: 'Files');
      final inFlight = {...state.foldersInFlight}..remove(normalised);
      state = state.copyWith(foldersInFlight: inFlight, error: e.message);
      return false;
    } catch (e) {
      final msg = ApiException.from(e).message;
      developer.log('files/delete-folder failed: $msg', name: 'Files');
      final inFlight = {...state.foldersInFlight}..remove(normalised);
      state = state.copyWith(foldersInFlight: inFlight, error: msg);
      return false;
    }
  }

  /// Returns the created [UploadedFile] on success, or `null` on failure
  /// (the error message is stored on state for the UI to surface).
  Future<UploadedFile?> upload({
    required List<int> bytes,
    required String filename,
    String folderPath = '/',
  }) async {
    state = state.copyWith(
      isUploading: true,
      uploadProgress: 0,
      clearError: true,
      clearLastUpload: true,
    );
    try {
      final created = await _api.uploadPdf(
        bytes: bytes,
        filename: filename,
        folderPath: folderPath,
        onSendProgress: (sent, total) {
          if (!mounted) return;
          final pct = total > 0 ? sent / total : 0.0;
          state = state.copyWith(uploadProgress: pct);
        },
      );
      // Drop pending entry for the folder we just uploaded into.
      final updatedPending = state.pendingFolderPaths
          .where((p) => p != _normaliseFolder(created.folderPath))
          .toSet();
      if (updatedPending.length != state.pendingFolderPaths.length) {
        await _persistPendingFolders(updatedPending);
      }
      final nextAllFiles = [created, ...state.allFiles];
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 1.0,
        files: created.folderPath == state.currentFolderPath
            ? [created, ...state.files]
            : state.files,
        allFiles: nextAllFiles,
        pendingFolderPaths: updatedPending,
        folderPaths: _mergeFolderPaths(
          state.folderPaths,
          nextAllFiles,
          updatedPending,
        ),
        lastUploadedFilename: created.filename,
      );
      await _activity.recordFileUploaded(
        fileId: created.fileId,
        filename: created.filename,
      );
      return created;
    } on ApiException catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 0,
        error: e.message,
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 0,
        error: ApiException.from(e).message,
      );
      return null;
    }
  }

  /// Deletes a file remotely and removes it from the local list on success.
  /// Returns `true` when the backend confirms the delete, `false` otherwise
  /// (the error message is set on state for the UI to surface).
  Future<bool> deleteFile(UploadedFile file) async {
    if (state.deletingIds.contains(file.fileId)) return false;
    state = state.copyWith(
      deletingIds: {...state.deletingIds, file.fileId},
      clearError: true,
    );
    try {
      await _api.deleteFile(file.fileId);
      final next = {...state.deletingIds}..remove(file.fileId);
      final nextAllFiles = state.allFiles
          .where((f) => f.fileId != file.fileId)
          .toList(growable: false);
      state = state.copyWith(
        deletingIds: next,
        files: state.files
            .where((f) => f.fileId != file.fileId)
            .toList(growable: false),
        allFiles: nextAllFiles,
        folderPaths: _mergeFolderPaths(
          state.folderPaths,
          nextAllFiles,
          state.pendingFolderPaths,
        ),
      );
      await _activity.recordFileDeleted(
        fileId: file.fileId,
        filename: file.filename,
      );
      return true;
    } on ApiException catch (e) {
      final next = {...state.deletingIds}..remove(file.fileId);
      state = state.copyWith(deletingIds: next, error: e.message);
      return false;
    } catch (e) {
      final next = {...state.deletingIds}..remove(file.fileId);
      state = state.copyWith(
        deletingIds: next,
        error: ApiException.from(e).message,
      );
      return false;
    }
  }

  /// Best-effort fetch of the raw PDF bytes for a previously uploaded file.
  /// Throws an [ApiException] on failure so callers can decide how to
  /// surface the error (typically a snackbar).
  Future<List<int>> downloadBytes(String fileId) {
    return _api.downloadBytes(fileId);
  }

  void clearError() => state = state.copyWith(clearError: true);

  void clearLastUploadFlag() =>
      state = state.copyWith(clearLastUpload: true);

  static List<String> _mergeFolderPaths(
    List<String> serverFolders,
    List<UploadedFile> files,
    Set<String> pending,
  ) {
    final folders = <String>{'/'};
    for (final folder in serverFolders) {
      folders.add(_normaliseFolder(folder));
    }
    for (final file in files) {
      folders.add(_normaliseFolder(file.folderPath));
    }
    for (final folder in pending) {
      folders.add(_normaliseFolder(folder));
    }
    final sorted = folders.toList()
      ..sort((a, b) {
        if (a == '/') return -1;
        if (b == '/') return 1;
        return a.compareTo(b);
      });
    return sorted;
  }

  static String _normaliseFolder(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '/';
    final noTrailing = trimmed.endsWith('/') && trimmed.length > 1
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    return noTrailing.startsWith('/') ? noTrailing : '/$noTrailing';
  }

  static String _leafName(String path) {
    if (path.isEmpty || path == '/') return 'Root';
    final parts = path.split('/').where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return 'Root';
    return parts.last;
  }
}

final filesControllerProvider =
    StateNotifierProvider<FilesController, FilesListState>((ref) {
  return FilesController(ref);
});
