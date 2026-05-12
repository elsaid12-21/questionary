import 'package:intl/intl.dart';

/// One row in `GET /files` / one created file from `POST /files/upload`.
class UploadedFile {
  const UploadedFile({
    required this.fileId,
    required this.filename,
    required this.folderPath,
    required this.sizeBytes,
    required this.contentType,
    required this.createdAt,
    this.documentId,
  });

  factory UploadedFile.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['created_at'];
    DateTime created;
    if (createdRaw is String) {
      created = DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now();
    } else if (createdRaw is DateTime) {
      created = createdRaw.toLocal();
    } else {
      created = DateTime.now();
    }
    return UploadedFile(
      fileId: (json['file_id'] as String?) ?? '',
      filename: (json['filename'] as String?) ?? 'Untitled',
      folderPath: (json['folder_path'] as String?) ?? '/',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      contentType:
          (json['content_type'] as String?) ?? 'application/octet-stream',
      createdAt: created,
      documentId: json['document_id'] as String?,
    );
  }

  final String fileId;
  final String filename;
  final String folderPath;
  final int sizeBytes;
  final String contentType;
  final DateTime createdAt;
  final String? documentId;

  UploadedFile copyWith({
    String? fileId,
    String? filename,
    String? folderPath,
    int? sizeBytes,
    String? contentType,
    DateTime? createdAt,
    String? documentId,
  }) {
    return UploadedFile(
      fileId: fileId ?? this.fileId,
      filename: filename ?? this.filename,
      folderPath: folderPath ?? this.folderPath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      contentType: contentType ?? this.contentType,
      createdAt: createdAt ?? this.createdAt,
      documentId: documentId ?? this.documentId,
    );
  }

  /// "2.4 MB · uploaded 3h ago" style label for tile metadata.
  String formatMeta({DateTime? now}) {
    final ts = now ?? DateTime.now();
    final delta = ts.difference(createdAt);
    final size = _formatBytes(sizeBytes);
    final when = _humanizeDelta(delta, createdAt);
    return '$size · $when';
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var idx = 0;
    var v = bytes.toDouble();
    while (v >= 1024 && idx < units.length - 1) {
      v /= 1024;
      idx++;
    }
    return '${v.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
  }

  static String _humanizeDelta(Duration delta, DateTime ts) {
    if (delta.isNegative) return 'just now';
    if (delta.inMinutes < 1) return 'just now';
    if (delta.inMinutes < 60) return 'uploaded ${delta.inMinutes}m ago';
    if (delta.inHours < 24) return 'uploaded ${delta.inHours}h ago';
    if (delta.inDays < 7) return 'uploaded ${delta.inDays}d ago';
    return 'uploaded ${DateFormat.yMMMd().format(ts)}';
  }
}

/// Wrapper for `GET /files`.
class FileListResponse {
  const FileListResponse({required this.files, required this.total});

  factory FileListResponse.fromJson(Map<String, dynamic> json) {
    final raw = (json['files'] as List?) ?? const [];
    return FileListResponse(
      files: [
        for (final item in raw)
          if (item is Map) UploadedFile.fromJson(Map<String, dynamic>.from(item)),
      ],
      total: (json['total'] as num?)?.toInt() ?? raw.length,
    );
  }

  final List<UploadedFile> files;
  final int total;
}

/// Response wrapper for `GET /files/folders`.
class FolderListResponse {
  const FolderListResponse({required this.folders});

  factory FolderListResponse.fromJson(Map<String, dynamic> json) {
    return FolderListResponse(
      folders: [
        for (final raw in (json['folders'] as List? ?? const []))
          _normaliseFolder(raw?.toString() ?? '/'),
      ],
    );
  }

  final List<String> folders;

  static String _normaliseFolder(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/') return '/';
    final noTrailing = trimmed.endsWith('/') && trimmed.length > 1
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    return noTrailing.startsWith('/') ? noTrailing : '/$noTrailing';
  }
}
