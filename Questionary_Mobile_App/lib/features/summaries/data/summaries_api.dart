import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'summary_models.dart';

class SummariesApi {
  SummariesApi(this._dio);

  final Dio _dio;

  /// `GET /summaries`.
  Future<SummaryListResponse> listSummaries() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/summaries');
      return SummaryListResponse.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `GET /summaries/{summary_id}` — full summary detail.
  Future<SummaryItem> getSummary(String summaryId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/summaries/$summaryId',
      );
      return SummaryItem.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `DELETE /summaries/{summary_id}` — soft-deletes the summary on the
  /// server. Backend returns `{message, summary_id}` on success.
  Future<void> deleteSummary(String summaryId) async {
    try {
      await _dio.delete<dynamic>('/summaries/$summaryId');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /agents/summary` — multipart upload of one or more PDFs.
  ///
  /// `summaryLength` must be one of: `brief`, `medium`, `detailed`.
  Future<GeneratedSummary> generateSummary({
    required List<({String filename, List<int> bytes})> files,
    required String title,
    String summaryLength = 'medium',
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final formMap = <String, dynamic>{
        'files': [
          for (final f in files)
            MultipartFile.fromBytes(
              f.bytes,
              filename: f.filename,
              contentType: DioMediaType('application', 'pdf'),
            ),
        ],
        'title': title,
        'summary_length': summaryLength,
      };
      final res = await _dio.post<Map<String, dynamic>>(
        '/agents/summary',
        data: FormData.fromMap(formMap),
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 3),
        ),
        onSendProgress: onSendProgress,
      );
      return GeneratedSummary.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
