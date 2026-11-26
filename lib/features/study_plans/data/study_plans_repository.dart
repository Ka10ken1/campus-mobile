import '../../../core/network/api_client.dart';
import 'models.dart';

class StudyPlansRepository {
  StudyPlansRepository(this._client);

  final ApiClient _client;

  Future<List<StudyPlan>> getPlans(StudyPlanStatus status) async {
    final response = await _client.dio.get<List<dynamic>>('/study-plans', queryParameters: {'status': status.apiValue});

    return response.data!.map((x) => StudyPlan.fromJson(x as Map<String, dynamic>)).toList();
  }

  Future<StudyPlanDetails> getPlan(String id) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/study-plans/$id');

    return StudyPlanDetails.fromJson(response.data!);
  }

  Future<StudyPlan> createPlan(PlanInput input) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/study-plans', data: input.toJson());

    return StudyPlan.fromJson(response.data!);
  }

  Future<StudyPlan> updatePlan(String id, PlanInput input) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/study-plans/$id', data: input.toJson());

    return StudyPlan.fromJson(response.data!);
  }

  Future<void> completePlan(String id) => _client.dio.post<void>('/study-plans/$id/complete');

  Future<void> archivePlan(String id) => _client.dio.post<void>('/study-plans/$id/archive');

  Future<void> restorePlan(String id) => _client.dio.post<void>('/study-plans/$id/restore');

  Future<void> deletePlan(String id) => _client.dio.delete<void>('/study-plans/$id');

  Future<StudyTopic> createTopic(String planId, TopicInput input) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/study-plans/$planId/topics', data: input.toJson());

    return StudyTopic.fromJson(response.data!);
  }

  Future<StudyTopic> updateTopic(String planId, String topicId, TopicInput input) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/study-plans/$planId/topics/$topicId',
      data: input.toJson(),
    );

    return StudyTopic.fromJson(response.data!);
  }

  Future<void> deleteTopic(String planId, String topicId) => _client.dio.delete<void>('/study-plans/$planId/topics/$topicId');

  Future<void> reorderTopics(String planId, List<String> topicIds) =>
      _client.dio.put<void>('/study-plans/$planId/topics/order', data: {'ids': topicIds});

  Future<void> addAttachment(String planId, String topicId, String fileId) =>
      _client.dio.post<void>('/study-plans/$planId/topics/$topicId/attachments', data: {'fileId': fileId});

  Future<void> deleteAttachment(String planId, String topicId, String attachmentId) =>
      _client.dio.delete<void>('/study-plans/$planId/topics/$topicId/attachments/$attachmentId');

  Future<List<StudyQuestion>> getQuestions(String planId, String topicId) async {
    final response = await _client.dio.get<List<dynamic>>('/study-plans/$planId/topics/$topicId/questions');

    return response.data!.map((x) => StudyQuestion.fromJson(x as Map<String, dynamic>)).toList();
  }

  Future<void> createQuestion(String planId, String topicId, QuestionInput input) =>
      _client.dio.post<void>('/study-plans/$planId/topics/$topicId/questions', data: input.toJson());

  Future<void> updateQuestion(String planId, String topicId, String questionId, QuestionInput input) =>
      _client.dio.put<void>('/study-plans/$planId/topics/$topicId/questions/$questionId', data: input.toJson());

  Future<void> deleteQuestion(String planId, String topicId, String questionId) =>
      _client.dio.delete<void>('/study-plans/$planId/topics/$topicId/questions/$questionId');

  Future<QuestionAttempt> answerQuestion(
    String planId,
    String topicId,
    String questionId, {
    List<String> answerIds = const [],
    String? responseText,
    String? responseFileId,
    String? responseUrl,
    bool? isCorrect,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/study-plans/$planId/topics/$topicId/questions/$questionId/attempts',
      data: {
        'answerIds': answerIds,
        'responseText': responseText,
        'responseFileId': responseFileId,
        'responseUrl': responseUrl,
        'isCorrect': isCorrect,
      },
    );

    return QuestionAttempt.fromJson(response.data!);
  }

  Future<void> logStudy(String planId, {required DateTime studiedOn, required int minutes, required List<String> topicIds}) =>
      _client.dio.post<void>(
        '/study-plans/$planId/entries',
        data: {'studiedOn': formatApiDate(studiedOn), 'minutes': minutes, 'topicIds': topicIds},
      );
}

class PlanInput {
  const PlanInput({
    required this.kind,
    required this.title,
    required this.studyWeekdays,
    required this.minutesPerDay,
    required this.timeZoneId,
    this.notes,
    this.examDate,
    this.reminderTime,
  });

  final StudyPlanKind kind;
  final String title;
  final String? notes;
  final DateTime? examDate;
  final List<int> studyWeekdays;
  final int minutesPerDay;
  final String timeZoneId;
  final (int, int)? reminderTime;

  Map<String, dynamic> toJson() => {
    'kind': kind.apiValue,
    'title': title,
    'notes': notes,
    'examDate': examDate == null ? null : formatApiDate(examDate!),
    'studyWeekdays': studyWeekdays.map(weekdayToApi).toList(),
    'minutesPerDay': minutesPerDay,
    'timeZoneId': timeZoneId,
    'reminderTime': switch (reminderTime) {
      (final hour, final minute) => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
      null => null,
    },
  };
}

class TopicInput {
  const TopicInput({required this.title, this.notes, this.confidence, this.estimatedMinutes});

  final String title;
  final String? notes;
  final TopicConfidence? confidence;
  final int? estimatedMinutes;

  Map<String, dynamic> toJson() => {
    'title': title,
    'notes': notes,
    'confidence': confidence?.apiValue,
    'estimatedMinutes': estimatedMinutes,
  };
}

class QuestionInput {
  const QuestionInput({required this.type, required this.title, required this.answers, this.explanation});

  final QuestionType type;
  final String title;
  final String? explanation;
  final List<AnswerDraft> answers;

  Map<String, dynamic> toJson() => {
    'type': type.apiValue,
    'title': title,
    'explanation': explanation,
    'answers': answers.map((x) => x.toJson()).toList(),
  };
}
