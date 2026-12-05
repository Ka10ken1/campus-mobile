enum StudyPlanKind {
  exam(1, 'Exam', 'Exam'),
  selfPaced(2, 'SelfPaced', 'Self-paced');

  const StudyPlanKind(this.id, this.apiValue, this.label);

  final int id;
  final String apiValue;
  final String label;

  static StudyPlanKind parse(String value) => values.firstWhere((x) => x.apiValue == value);
}

enum StudyPlanStatus {
  all(4, 'All', 'All'),
  active(1, 'Active', 'Active'),
  completed(2, 'Completed', 'Completed'),
  archived(3, 'Archived', 'Archived');

  const StudyPlanStatus(this.id, this.apiValue, this.label);

  final int id;
  final String apiValue;
  final String label;
}

enum TopicConfidence {
  notStarted(1, 'NotStarted', 'Not started'),
  shaky(2, 'Shaky', 'Shaky'),
  okay(3, 'Okay', 'Okay'),
  confident(4, 'Confident', 'Confident');

  const TopicConfidence(this.id, this.apiValue, this.label);

  final int id;
  final String apiValue;
  final String label;

  static TopicConfidence parse(String value) => values.firstWhere((x) => x.apiValue == value);
}

enum QuestionType {
  singleChoice(1, 'SingleChoice', 'One answer'),
  multipleChoice(2, 'MultipleChoice', 'Several answers'),
  text(3, 'Text', 'Written'),
  file(4, 'File', 'File'),
  link(5, 'Link', 'Link');

  const QuestionType(this.id, this.apiValue, this.label);

  final int id;
  final String apiValue;
  final String label;

  bool get isChoice => this == singleChoice || this == multipleChoice;

  static QuestionType parse(String value) => values.firstWhere((x) => x.apiValue == value);
}

enum ScheduleStatus {
  onTrack('OnTrack'),
  behind('Behind'),
  notEnoughTime('NotEnoughTime'),
  examPassed('ExamPassed');

  const ScheduleStatus(this.apiValue);

  final String apiValue;

  static ScheduleStatus parse(String value) => values.firstWhere((x) => x.apiValue == value);
}

const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// Converts the API's day names to [DateTime.weekday] numbers (Monday = 1).
int weekdayFromApi(String name) => _weekdayNames.indexOf(name) + 1;

int weekdayToApi(int weekday) => weekday % DateTime.daysPerWeek;

/// A calendar date without a time, as the API sends it (yyyy-MM-dd).
DateTime parseDate(String value) {
  final parts = value.split('-').map(int.parse).toList();

  return DateTime(parts[0], parts[1], parts[2]);
}

String formatApiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class ConfidenceCounts {
  const ConfidenceCounts({required this.notStarted, required this.shaky, required this.okay, required this.confident});

  final int notStarted;
  final int shaky;
  final int okay;
  final int confident;

  int get total => notStarted + shaky + okay + confident;

  factory ConfidenceCounts.fromJson(Map<String, dynamic> json) => ConfidenceCounts(
    notStarted: json['notStarted'] as int,
    shaky: json['shaky'] as int,
    okay: json['okay'] as int,
    confident: json['confident'] as int,
  );
}

class StudyPlanProgress {
  const StudyPlanProgress({
    required this.today,
    required this.isStudyDay,
    required this.status,
    required this.daysBehind,
    required this.remainingMinutes,
    required this.minutesToday,
    required this.minutesThisWeek,
    required this.plannedMinutesThisWeek,
    required this.sessionsThisWeek,
    required this.plannedSessionsThisWeek,
    required this.currentStreak,
    required this.confidence,
    this.daysLeft,
    this.studyDaysLeft,
    this.requiredMinutesPerDay,
  });

  final DateTime today;
  final bool isStudyDay;
  final ScheduleStatus status;
  final int daysBehind;
  final int? daysLeft;
  final int? studyDaysLeft;
  final int remainingMinutes;
  final int? requiredMinutesPerDay;
  final int minutesToday;
  final int minutesThisWeek;
  final int plannedMinutesThisWeek;
  final int sessionsThisWeek;
  final int plannedSessionsThisWeek;
  final int currentStreak;
  final ConfidenceCounts confidence;

  factory StudyPlanProgress.fromJson(Map<String, dynamic> json) => StudyPlanProgress(
    today: parseDate(json['today'] as String),
    isStudyDay: json['isStudyDay'] as bool,
    status: ScheduleStatus.parse(json['status'] as String),
    daysBehind: json['daysBehind'] as int,
    daysLeft: json['daysLeft'] as int?,
    studyDaysLeft: json['studyDaysLeft'] as int?,
    remainingMinutes: json['remainingMinutes'] as int,
    requiredMinutesPerDay: json['requiredMinutesPerDay'] as int?,
    minutesToday: json['minutesToday'] as int,
    minutesThisWeek: json['minutesThisWeek'] as int,
    plannedMinutesThisWeek: json['plannedMinutesThisWeek'] as int,
    sessionsThisWeek: json['sessionsThisWeek'] as int,
    plannedSessionsThisWeek: json['plannedSessionsThisWeek'] as int,
    currentStreak: json['currentStreak'] as int,
    confidence: ConfidenceCounts.fromJson(json['confidence'] as Map<String, dynamic>),
  );
}

class StudyPlan {
  const StudyPlan({
    required this.id,
    required this.kind,
    required this.title,
    required this.studyWeekdays,
    required this.minutesPerDay,
    required this.timeZoneId,
    required this.isLocked,
    required this.progress,
    required this.createdAt,
    this.notes,
    this.examDate,
    this.reminderTime,
    this.completedAt,
    this.archivedAt,
  });

  final String id;
  final StudyPlanKind kind;
  final String title;
  final String? notes;
  final DateTime? examDate;

  /// [DateTime.weekday] numbers, Monday = 1.
  final List<int> studyWeekdays;
  final int minutesPerDay;
  final String timeZoneId;

  /// Hour and minute, local to [timeZoneId].
  final (int, int)? reminderTime;
  final DateTime? completedAt;
  final DateTime? archivedAt;

  /// Over the service tier's active plan limit: viewable and practicable, but not editable.
  final bool isLocked;
  final StudyPlanProgress progress;
  final DateTime createdAt;

  bool get isActive => completedAt == null && archivedAt == null;

  bool get isEditable => isActive && !isLocked;

  factory StudyPlan.fromJson(Map<String, dynamic> json) {
    final reminder = json['reminderTime'] as String?;
    final reminderParts = reminder?.split(':').map(int.parse).toList();

    return StudyPlan(
      id: json['id'] as String,
      kind: StudyPlanKind.parse(json['kind'] as String),
      title: json['title'] as String,
      notes: json['notes'] as String?,
      examDate: json['examDate'] == null ? null : parseDate(json['examDate'] as String),
      studyWeekdays: (json['studyWeekdays'] as List<dynamic>).map((x) => weekdayFromApi(x as String)).toList(),
      minutesPerDay: json['minutesPerDay'] as int,
      timeZoneId: json['timeZoneId'] as String,
      reminderTime: reminderParts == null ? null : (reminderParts[0], reminderParts[1]),
      completedAt: json['completedAt'] == null ? null : DateTime.parse(json['completedAt'] as String).toLocal(),
      archivedAt: json['archivedAt'] == null ? null : DateTime.parse(json['archivedAt'] as String).toLocal(),
      isLocked: json['isLocked'] as bool,
      progress: StudyPlanProgress.fromJson(json['progress'] as Map<String, dynamic>),
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
    );
  }
}

class StudyFile {
  const StudyFile({required this.id, required this.contentType, required this.sizeBytes, this.fileName, this.url});

  final String id;
  final String contentType;
  final String? fileName;
  final int sizeBytes;
  final String? url;

  factory StudyFile.fromJson(Map<String, dynamic> json) => StudyFile(
    id: json['id'] as String,
    contentType: json['contentType'] as String,
    fileName: json['fileName'] as String?,
    sizeBytes: json['sizeBytes'] as int,
    url: json['url'] as String?,
  );
}

class TopicAttachment {
  const TopicAttachment({required this.id, required this.file});

  final String id;
  final StudyFile file;

  factory TopicAttachment.fromJson(Map<String, dynamic> json) => TopicAttachment(
    id: json['id'] as String,
    file: StudyFile.fromJson(json['file'] as Map<String, dynamic>),
  );
}

class StudyTopic {
  const StudyTopic({
    required this.id,
    required this.title,
    required this.orderIndex,
    required this.confidence,
    required this.questionCount,
    required this.attachments,
    this.notes,
    this.estimatedMinutes,
    this.lastStudiedOn,
  });

  final String id;
  final String title;
  final String? notes;
  final int orderIndex;
  final TopicConfidence confidence;
  final int? estimatedMinutes;
  final DateTime? lastStudiedOn;
  final int questionCount;
  final List<TopicAttachment> attachments;

  factory StudyTopic.fromJson(Map<String, dynamic> json) => StudyTopic(
    id: json['id'] as String,
    title: json['title'] as String,
    notes: json['notes'] as String?,
    orderIndex: json['orderIndex'] as int,
    confidence: TopicConfidence.parse(json['confidence'] as String),
    estimatedMinutes: json['estimatedMinutes'] as int?,
    lastStudiedOn: json['lastStudiedOn'] == null ? null : parseDate(json['lastStudiedOn'] as String),
    questionCount: json['questionCount'] as int,
    attachments: (json['attachments'] as List<dynamic>)
        .map((x) => TopicAttachment.fromJson(x as Map<String, dynamic>))
        .toList(),
  );
}

class TodayTopic {
  const TodayTopic({required this.topicId, required this.title, required this.minutes, required this.isReview});

  final String topicId;
  final String title;
  final int minutes;
  final bool isReview;

  factory TodayTopic.fromJson(Map<String, dynamic> json) => TodayTopic(
    topicId: json['topicId'] as String,
    title: json['title'] as String,
    minutes: json['minutes'] as int,
    isReview: json['isReview'] as bool,
  );
}

class StudyToday {
  const StudyToday({
    required this.plannedMinutes,
    required this.remainingMinutes,
    required this.includesCatchUp,
    required this.topics,
  });

  final int plannedMinutes;
  final int remainingMinutes;
  final bool includesCatchUp;
  final List<TodayTopic> topics;

  factory StudyToday.fromJson(Map<String, dynamic> json) => StudyToday(
    plannedMinutes: json['plannedMinutes'] as int,
    remainingMinutes: json['remainingMinutes'] as int,
    includesCatchUp: json['includesCatchUp'] as bool,
    topics: (json['topics'] as List<dynamic>).map((x) => TodayTopic.fromJson(x as Map<String, dynamic>)).toList(),
  );
}

class StudyPlanDetails {
  const StudyPlanDetails({required this.plan, required this.today, required this.topics});

  final StudyPlan plan;
  final StudyToday today;
  final List<StudyTopic> topics;

  factory StudyPlanDetails.fromJson(Map<String, dynamic> json) => StudyPlanDetails(
    plan: StudyPlan.fromJson(json['plan'] as Map<String, dynamic>),
    today: StudyToday.fromJson(json['today'] as Map<String, dynamic>),
    topics: (json['topics'] as List<dynamic>).map((x) => StudyTopic.fromJson(x as Map<String, dynamic>)).toList(),
  );
}

class QuestionAnswer {
  const QuestionAnswer({required this.id, required this.isCorrect, this.text, this.file, this.url});

  final String id;
  final String? text;
  final StudyFile? file;
  final String? url;
  final bool isCorrect;

  factory QuestionAnswer.fromJson(Map<String, dynamic> json) => QuestionAnswer(
    id: json['id'] as String,
    text: json['text'] as String?,
    file: json['file'] == null ? null : StudyFile.fromJson(json['file'] as Map<String, dynamic>),
    url: json['url'] as String?,
    isCorrect: json['isCorrect'] as bool,
  );
}

class StudyQuestion {
  const StudyQuestion({
    required this.id,
    required this.topicId,
    required this.type,
    required this.title,
    required this.answers,
    required this.attemptCount,
    required this.correctAttemptCount,
    this.explanation,
    this.lastAttemptCorrect,
  });

  final String id;
  final String topicId;
  final QuestionType type;
  final String title;
  final String? explanation;
  final List<QuestionAnswer> answers;
  final int attemptCount;
  final int correctAttemptCount;
  final bool? lastAttemptCorrect;

  factory StudyQuestion.fromJson(Map<String, dynamic> json) => StudyQuestion(
    id: json['id'] as String,
    topicId: json['topicId'] as String,
    type: QuestionType.parse(json['type'] as String),
    title: json['title'] as String,
    explanation: json['explanation'] as String?,
    answers: (json['answers'] as List<dynamic>).map((x) => QuestionAnswer.fromJson(x as Map<String, dynamic>)).toList(),
    attemptCount: json['attemptCount'] as int,
    correctAttemptCount: json['correctAttemptCount'] as int,
    lastAttemptCorrect: json['lastAttemptCorrect'] as bool?,
  );
}

class QuestionAttempt {
  const QuestionAttempt({required this.id, required this.isCorrect, required this.selectedAnswerIds});

  final String id;
  final bool isCorrect;
  final List<String> selectedAnswerIds;

  factory QuestionAttempt.fromJson(Map<String, dynamic> json) => QuestionAttempt(
    id: json['id'] as String,
    isCorrect: json['isCorrect'] as bool,
    selectedAnswerIds: (json['selectedAnswerIds'] as List<dynamic>).cast<String>(),
  );
}

/// An answer being written in the question form; [id] is set for answers the question already has.
class AnswerDraft {
  const AnswerDraft({this.id, this.text, this.fileId, this.url, this.isCorrect = false});

  final String? id;
  final String? text;
  final String? fileId;
  final String? url;
  final bool isCorrect;

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'fileId': fileId, 'url': url, 'isCorrect': isCorrect};
}
