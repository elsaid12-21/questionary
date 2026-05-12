import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'file_models.dart';

/// Thin client for `/files/*` endpoints. The bound `Dio` already has the
/// `AuthInterceptor` attached, so calls automatically carry the Bearer token.
class FilesApi {
  FilesApi(this._dio);

  final Dio _dio;

  /// `GET /files` — optionally scoped to a folder path.
  Future<FileListResponse> listFiles({String? folderPath}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/files',
        queryParameters: {
          if (folderPath != null && folderPath.isNotEmpty) 'folder_path': folderPath,
        },
      );
      return FileListResponse.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `GET /files/folders` — returns every logical folder path for the user.
  Future<FolderListResponse> listFolders() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/files/folders');
      return FolderListResponse.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /files/upload` — multipart form upload of a single PDF.
  ///
  /// `bytes` + `filename` come straight from `file_picker`. `folderPath`
  /// defaults to `/` to match the backend default.
  Future<UploadedFile> uploadPdf({
    required List<int> bytes,
    required String filename,
    String folderPath = '/',
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType('application', 'pdf'),
        ),
        'folder_path': folderPath,
      });
      final res = await _dio.post<Map<String, dynamic>>(
        '/files/upload',
        data: form,
        options: Options(contentType: 'multipart/form-data'),
        onSendProgress: onSendProgress,
      );
      return UploadedFile.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `DELETE /files/{file_id}`.
  Future<void> deleteFile(String fileId) async {
    try {
      await _dio.delete<dynamic>('/files/$fileId');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `PATCH /files/{file_id}` — moves the file to a new logical folder
  /// path and/or renames it. Returns the updated [UploadedFile].
  Future<UploadedFile> moveFile(
    String fileId, {
    String? folderPath,
    String? filename,
  }) async {
    if (folderPath == null && filename == null) {
      throw ArgumentError(
        'moveFile requires either folderPath or filename to be provided.',
      );
    }
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/files/$fileId',
        data: {
          if (folderPath != null) 'folder_path': folderPath,
          if (filename != null) 'filename': filename,
        },
      );
      return UploadedFile.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `GET /files/{file_id}/download` — returns the raw PDF bytes.
  ///
  /// Used by the "From My Files" source path in the AI generation sheets:
  /// re-fetches an already-uploaded PDF so we can re-feed it to the
  /// multipart `/agents/*` endpoints without forcing the user to pick a
  /// fresh file from their device.
  Future<List<int>> downloadBytes(String fileId) async {
    try {
      final res = await _dio.get<List<int>>(
        '/files/$fileId/download',
        options: Options(responseType: ResponseType.bytes),
      );
      return res.data ?? const [];
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
