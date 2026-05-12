import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import 'quiz_models.dart';

/// Thin client for question-set & MCQ-generation endpoints.
class QuizApi {
  QuizApi(this._dio);

  final Dio _dio;

  /// `GET /question-sets` — returns the list of MCQ sets owned by the user.
  Future<List<QuestionSetSummary>> listQuestionSets() async {
    try {
      final res = await _dio.get<List<dynamic>>('/question-sets');
      return [
        for (final raw in res.data ?? const [])
          if (raw is Map)
            QuestionSetSummary.fromJson(Map<String, dynamic>.from(raw)),
      ];
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `DELETE /question-sets/{set_id}` — removes a question set and its
  /// associated questions/quiz sessions on the backend.
  Future<void> deleteQuestionSet(String setId) async {
    try {
      await _dio.delete<dynamic>('/question-sets/$setId');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /agents/mcq` — multipart upload of one or more PDFs.
  ///
  /// Body fields (per backend schema):
  ///   * `files` (UploadFile[])
  ///   * `num_questions` (int, 1..100)
  ///   * `set_title` (str, 1..200)
  ///   * `set_description` (str, 0..1000) — optional
  Future<GeneratedMcqSet> generateMcq({
    required List<({String filename, List<int> bytes})> files,
    required int numQuestions,
    required String setTitle,
    String? setDescription,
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
        'num_questions': numQuestions,
        'set_title': setTitle,
        if (setDescription != null && setDescription.isNotEmpty)
          'set_description': setDescription,
      };
      final res = await _dio.post<Map<String, dynamic>>(
        '/agents/mcq',
        data: FormData.fromMap(formMap),
        options: Options(
          contentType: 'multipart/form-data',
          // AI generation can take 30–60s; keep a generous receive timeout.
          receiveTimeout: const Duration(minutes: 3),
        ),
        onSendProgress: onSendProgress,
      );
      return GeneratedMcqSet.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /question-sets/{set_id}/quiz/start` — begins a quiz session.
  ///
  /// Body fields (per backend `QuizStartRequest`):
  ///   * `time_limit_seconds` (int, optional)
  ///   * `shuffle` (bool, default true)
  Future<QuizSession> startQuiz({
    required String setId,
    int? timeLimitSeconds,
    bool shuffle = true,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/question-sets/$setId/quiz/start',
        data: <String, dynamic>{
          if (timeLimitSeconds != null)
            'time_limit_seconds': timeLimitSeconds,
          'shuffle': shuffle,
        },
      );
      return QuizSession.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /question-sets/{set_id}/quiz/submit` — submits the user's
  /// answers and returns the graded result.
  ///
  /// FastAPI accepts two `Body(...)` params at this route, which it merges
  /// into one JSON body keyed by parameter name:
  /// ```json
  /// {
  ///   "quiz_session_id": "<uuid>",
  ///   "submission": {
  ///     "answers": [{"question_id": "<uuid>", "selected_answer": 0}, ...],
  ///     "time_taken_seconds": 60
  ///   }
  /// }
  /// ```
  Future<QuizResult> submitQuiz({
    required String setId,
    required String quizSessionId,
    required List<QuestionAnswer> answers,
    int? timeTakenSeconds,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/question-sets/$setId/quiz/submit',
        data: <String, dynamic>{
          'quiz_session_id': quizSessionId,
          'submission': {
            'answers': [for (final a in answers) a.toJson()],
            if (timeTakenSeconds != null)
              'time_taken_seconds': timeTakenSeconds,
          },
        },
      );
      return QuizResult.fromJson(res.data ?? const {});
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// `POST /question-sets/{set_id}/quiz/revision` — begins a revision
  /// session pulled from the wrong-answer pool.
  Future<QuizSession> startRevision({
    required String setId,
    required String originalQuizSessionId,
    required List<String> wrongQuestionIds,
    bool shuffle = true,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/question-sets/$setId/quiz/revision',
        data: <String, dynamic>{
          'original_quiz_session_id': originalQuizSessionId,
          'wrong_question_ids': wrongQuestionIds,
          'shuffle': shuffle,
        },
      );
      // Backend returns a `RevisionStart` whose shape is identical to
      // `QuizStart` aside from a different ID name. We map it into the
      // same `QuizSession` model and the controller reads
      // `revision_session_id` as the active session id.
      final raw = Map<String, dynamic>.from(res.data ?? const {});
      raw['quiz_session_id'] =
          raw['quiz_session_id'] ?? raw['revision_session_id'];
      return QuizSession.fromJson(raw);
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
