/// One row in `GET /question-sets`.
class QuestionSetSummary {
  const QuestionSetSummary({
    required this.setId,
    required this.title,
    required this.description,
    required this.questionsCount,
    required this.createdAt,
  });

  factory QuestionSetSummary.fromJson(Map<String, dynamic> json) {
    final created = json['created_at'];
    return QuestionSetSummary(
      setId: (json['set_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Untitled set',
      description: json['description'] as String?,
      questionsCount: (json['questions_count'] as num?)?.toInt() ?? 0,
      createdAt: created is String
          ? DateTime.tryParse(created)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
    );
  }

  final String setId;
  final String title;
  final String? description;
  final int questionsCount;
  final DateTime createdAt;
}

/// One MCQ in the response from `POST /agents/mcq`.
class GeneratedMcq {
  const GeneratedMcq({
    required this.questionText,
    required this.options,
    required this.correctAnswer,
    required this.explanation,
    required this.sourceFile,
  });

  factory GeneratedMcq.fromJson(Map<String, dynamic> json) {
    return GeneratedMcq(
      questionText: (json['question_text'] as String?) ?? '',
      options: [
        for (final raw in (json['options'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      correctAnswer: (json['correct_answer'] as num?)?.toInt() ?? 0,
      explanation: (json['explanation'] as String?) ?? '',
      sourceFile: (json['source_file'] as String?) ?? '',
    );
  }

  final String questionText;
  final List<String> options;
  final int correctAnswer;
  final String explanation;
  final String sourceFile;
}

/// Full response shape from `POST /agents/mcq`.
class GeneratedMcqSet {
  const GeneratedMcqSet({
    required this.setId,
    required this.setTitle,
    required this.questionsCreated,
    required this.questions,
    required this.sourceFiles,
  });

  factory GeneratedMcqSet.fromJson(Map<String, dynamic> json) {
    return GeneratedMcqSet(
      setId: (json['set_id'] as Object?)?.toString() ?? '',
      setTitle: (json['set_title'] as String?) ?? 'Untitled set',
      questionsCreated: (json['questions_created'] as num?)?.toInt() ?? 0,
      questions: [
        for (final raw in (json['questions'] as List? ?? const []))
          if (raw is Map)
            GeneratedMcq.fromJson(Map<String, dynamic>.from(raw)),
      ],
      sourceFiles: [
        for (final raw in (json['source_files'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
    );
  }

  final String setId;
  final String setTitle;
  final int questionsCreated;
  final List<GeneratedMcq> questions;
  final List<String> sourceFiles;
}

// ---------------------------------------------------------------------------
// Quiz session models — used by `/question-sets/{set_id}/quiz/start`,
// `/quiz/submit`, and `/quiz/revision`.
// ---------------------------------------------------------------------------

/// One question as returned by `/quiz/start` — no correct answer leaked.
class QuizQuestion {
  const QuizQuestion({
    required this.questionId,
    required this.questionText,
    required this.options,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    return QuizQuestion(
      questionId: (json['question_id'] as Object?)?.toString() ?? '',
      questionText: (json['question_text'] as String?) ?? '',
      options: [
        for (final raw in (json['options'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
    );
  }

  final String questionId;
  final String questionText;
  final List<String> options;
}

/// Response shape from `POST /question-sets/{set_id}/quiz/start`.
class QuizSession {
  const QuizSession({
    required this.quizSessionId,
    required this.setId,
    required this.title,
    required this.questions,
    this.timeLimitSeconds,
  });

  factory QuizSession.fromJson(Map<String, dynamic> json) {
    return QuizSession(
      quizSessionId: (json['quiz_session_id'] as Object?)?.toString() ?? '',
      setId: (json['set_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Quiz',
      questions: [
        for (final raw in (json['questions'] as List? ?? const []))
          if (raw is Map)
            QuizQuestion.fromJson(Map<String, dynamic>.from(raw)),
      ],
      timeLimitSeconds: (json['time_limit_seconds'] as num?)?.toInt(),
    );
  }

  final String quizSessionId;
  final String setId;
  final String title;
  final List<QuizQuestion> questions;
  final int? timeLimitSeconds;
}

/// One answer in a `QuizSubmission`.
class QuestionAnswer {
  const QuestionAnswer({
    required this.questionId,
    required this.selectedAnswer,
  });

  Map<String, dynamic> toJson() => {
        'question_id': questionId,
        'selected_answer': selectedAnswer,
      };

  final String questionId;

  /// `0..3` for an answered choice, or `-1` if the user skipped.
  final int selectedAnswer;
}

/// One graded question inside a [QuizResult].
class QuestionResult {
  const QuestionResult({
    required this.questionId,
    required this.questionText,
    required this.options,
    required this.correctAnswer,
    required this.userAnswer,
    required this.isCorrect,
    this.explanation,
  });

  factory QuestionResult.fromJson(Map<String, dynamic> json) {
    return QuestionResult(
      questionId: (json['question_id'] as Object?)?.toString() ?? '',
      questionText: (json['question_text'] as String?) ?? '',
      options: [
        for (final raw in (json['options'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
      correctAnswer: (json['correct_answer'] as num?)?.toInt() ?? 0,
      userAnswer: (json['user_answer'] as num?)?.toInt() ?? -1,
      isCorrect: json['is_correct'] == true,
      explanation: json['explanation'] as String?,
    );
  }

  final String questionId;
  final String questionText;
  final List<String> options;
  final int correctAnswer;
  final int userAnswer;
  final bool isCorrect;
  final String? explanation;
}

/// Response shape from `POST /question-sets/{set_id}/quiz/submit`.
class QuizResult {
  const QuizResult({
    required this.quizSessionId,
    required this.setId,
    required this.title,
    required this.totalQuestions,
    required this.correctCount,
    required this.wrongCount,
    required this.percentage,
    required this.results,
    required this.wrongQuestionIds,
    this.timeTakenSeconds,
  });

  factory QuizResult.fromJson(Map<String, dynamic> json) {
    return QuizResult(
      quizSessionId: (json['quiz_session_id'] as Object?)?.toString() ?? '',
      setId: (json['set_id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? 'Quiz',
      totalQuestions: (json['total_questions'] as num?)?.toInt() ?? 0,
      correctCount: (json['correct_count'] as num?)?.toInt() ?? 0,
      wrongCount: (json['wrong_count'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
      timeTakenSeconds: (json['time_taken_seconds'] as num?)?.toInt(),
      results: [
        for (final raw in (json['results'] as List? ?? const []))
          if (raw is Map)
            QuestionResult.fromJson(Map<String, dynamic>.from(raw)),
      ],
      wrongQuestionIds: [
        for (final raw in (json['wrong_question_ids'] as List? ?? const []))
          raw?.toString() ?? '',
      ],
    );
  }

  final String quizSessionId;
  final String setId;
  final String title;
  final int totalQuestions;
  final int correctCount;
  final int wrongCount;
  final double percentage;
  final int? timeTakenSeconds;
  final List<QuestionResult> results;
  final List<String> wrongQuestionIds;
}
