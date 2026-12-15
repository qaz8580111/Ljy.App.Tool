import 'soft_exam_enums.dart';
import '../soft_exam_json.dart';

/// 软考科目。
class SeSubject {
  const SeSubject({
    required this.subjectCode,
    required this.subjectName,
    this.questionCount = 0,
  });

  factory SeSubject.fromJson(Map<String, dynamic> json) => SeSubject(
    subjectCode: seAsString(json['SubjectCode']),
    subjectName: seAsString(json['SubjectName']),
    questionCount: seAsInt(json['QuestionCount']),
  );

  final String subjectCode;
  final String subjectName;
  final int questionCount;
}

/// 科目下的知识模块。
class SeModule {
  const SeModule({
    required this.moduleCode,
    required this.moduleName,
    this.questionCount = 0,
  });

  factory SeModule.fromJson(Map<String, dynamic> json) => SeModule(
    moduleCode: seAsString(json['ModuleCode']),
    moduleName: seAsString(json['ModuleName']),
    questionCount: seAsInt(json['QuestionCount']),
  );

  final String moduleCode;
  final String moduleName;
  final int questionCount;
}

/// 服务端下发的练习模式。
class SePracticeModeItem {
  const SePracticeModeItem({
    required this.practiceMode,
    required this.modeName,
    required this.description,
    this.defaultQuestionCount = 0,
    this.resultAfterSubmit = true,
  });

  factory SePracticeModeItem.fromJson(Map<String, dynamic> json) =>
      SePracticeModeItem(
        practiceMode: seAsInt(json['PracticeMode']),
        modeName: seAsString(json['ModeName']),
        description: seAsString(json['Description']),
        defaultQuestionCount: seAsInt(json['DefaultQuestionCount']),
        resultAfterSubmit: seAsBool(json['ResultAfterSubmit'], fallback: true),
      );

  final int practiceMode;
  final String modeName;
  final String description;
  final int defaultQuestionCount;
  final bool resultAfterSubmit;

  String get displayName => modeName.isEmpty
      ? SePracticeMode.label(practiceMode)
      : modeName;
}

class SeOption {
  const SeOption({
    required this.optionNo,
    required this.content,
    this.sortNo = 0,
  });

  factory SeOption.fromJson(Map<String, dynamic> json) => SeOption(
    optionNo: seAsString(json['OptionNo']).toUpperCase(),
    content: seAsString(json['Content']),
    sortNo: seAsInt(json['SortNo']),
  );

  final String optionNo;
  final String content;
  final int sortNo;
}

/// 题目实体。服务端拆分 SeQuestion / SeQuestionDetail，这里合并为同一模型：
/// 列表接口不带答案字段，详情接口携带答案、解析与知识点。
class SeQuestion {
  const SeQuestion({
    required this.id,
    required this.questionType,
    required this.stem,
    this.parentId,
    this.parentStem,
    this.subjectCode = '',
    this.subjectName = '',
    this.paperType = 0,
    this.moduleCode,
    this.moduleName,
    this.knowledgePoints,
    this.tags,
    this.difficulty = 0,
    this.score = 0,
    this.sourceType = 0,
    this.examYear,
    this.examSession,
    this.sortNo = 0,
    this.answer,
    this.analysis,
    this.options = const <SeOption>[],
    this.children = const <SeQuestion>[],
  });

  factory SeQuestion.fromJson(Map<String, dynamic> json) => SeQuestion(
    id: seAsInt(json['Id']),
    parentId: seAsNullableInt(json['ParentId']),
    parentStem: seAsNullableString(json['ParentStem']),
    subjectCode: seAsString(json['SubjectCode']),
    subjectName: seAsString(json['SubjectName']),
    paperType: seAsInt(json['PaperType']),
    questionType: seAsInt(json['QuestionType']),
    moduleCode: seAsNullableString(json['ModuleCode']),
    moduleName: seAsNullableString(json['ModuleName']),
    knowledgePoints: seAsNullableString(json['KnowledgePoints']),
    tags: seAsNullableString(json['Tags']),
    stem: seAsString(json['Stem']),
    difficulty: seAsInt(json['Difficulty']),
    score: seAsDouble(json['Score']),
    sourceType: seAsInt(json['SourceType']),
    examYear: seAsNullableInt(json['ExamYear']),
    examSession: seAsNullableInt(json['ExamSession']),
    sortNo: seAsInt(json['SortNo']),
    answer: seAsNullableString(json['Answer']),
    analysis: seAsNullableString(json['Analysis']),
    options: <SeOption>[
      for (final Map<String, dynamic> item in seAsMapList(json['Options']))
        SeOption.fromJson(item),
    ],
    children: <SeQuestion>[
      for (final Map<String, dynamic> item in seAsMapList(json['Children']))
        SeQuestion.fromJson(item),
    ],
  );

  final int id;
  final int? parentId;
  final String? parentStem;
  final String subjectCode;
  final String subjectName;
  final int paperType;
  final int questionType;
  final String? moduleCode;
  final String? moduleName;
  final String? knowledgePoints;
  final String? tags;
  final String stem;
  final int difficulty;
  final double score;
  final int sourceType;
  final int? examYear;
  final int? examSession;
  final int sortNo;
  final String? answer;
  final String? analysis;
  final List<SeOption> options;
  final List<SeQuestion> children;

  bool get isCaseGroup => questionType == SeQuestionType.caseGroup;
  bool get isEssay => questionType == SeQuestionType.essay;

  List<String> get knowledgePointList => seSplitTags(knowledgePoints);
  List<String> get tagList => seSplitTags(tags);

  /// 判断题服务端可能不返回选项，这里补齐「正确 / 错误」。
  List<SeOption> get displayOptions {
    if (questionType == SeQuestionType.judge && options.isEmpty) {
      return const <SeOption>[
        SeOption(optionNo: 'T', content: '正确'),
        SeOption(optionNo: 'F', content: '错误'),
      ];
    }
    return options;
  }

  String get sourceLabel {
    if (examYear == null || examYear == 0) return '';
    final String session = SeExamSession.label(examSession ?? 0);
    return session.isEmpty ? '$examYear 年' : '$examYear 年$session';
  }
}

/// StartPractice 返回值。
class SePracticeResult {
  const SePracticeResult({
    required this.batchNo,
    required this.practiceMode,
    required this.subjectCode,
    required this.total,
    required this.totalScore,
    required this.finished,
    required this.index,
    this.question,
  });

  factory SePracticeResult.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? question = seAsMap(json['Question']);
    return SePracticeResult(
      batchNo: seAsString(json['BatchNo']),
      practiceMode: seAsInt(json['PracticeMode']),
      subjectCode: seAsString(json['SubjectCode']),
      total: seAsInt(json['Total']),
      totalScore: seAsDouble(json['TotalScore']),
      finished: seAsBool(json['Finished']),
      index: seAsInt(json['Index']),
      question: question == null ? null : SeQuestion.fromJson(question),
    );
  }

  final String batchNo;
  final int practiceMode;
  final String subjectCode;
  final int total;
  final double totalScore;
  final bool finished;
  final int index;
  final SeQuestion? question;
}

/// GetNextQuestion 返回值。
class SeNextQuestionResult {
  const SeNextQuestionResult({
    required this.index,
    required this.total,
    required this.finished,
    this.question,
  });

  factory SeNextQuestionResult.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? question = seAsMap(json['Question']);
    return SeNextQuestionResult(
      index: seAsInt(json['Index']),
      total: seAsInt(json['Total']),
      finished: seAsBool(json['Finished']),
      question: question == null ? null : SeQuestion.fromJson(question),
    );
  }

  final int index;
  final int total;
  final bool finished;
  final SeQuestion? question;
}

/// SubmitAnswer 返回值；模拟考试场景可能为空。
class SeSubmitAnswerResult {
  const SeSubmitAnswerResult({
    required this.questionId,
    required this.isGraded,
    required this.isCorrect,
    required this.score,
    required this.maxScore,
    this.answer,
    this.analysis,
    this.knowledgePoints,
    this.moduleName,
  });

  factory SeSubmitAnswerResult.fromJson(Map<String, dynamic> json) =>
      SeSubmitAnswerResult(
        questionId: seAsInt(json['QuestionId']),
        isGraded: seAsBool(json['IsGraded']),
        isCorrect: seAsBool(json['IsCorrect']),
        score: seAsDouble(json['Score']),
        maxScore: seAsDouble(json['MaxScore']),
        answer: seAsNullableString(json['Answer']),
        analysis: seAsNullableString(json['Analysis']),
        knowledgePoints: seAsNullableString(json['KnowledgePoints']),
        moduleName: seAsNullableString(json['ModuleName']),
      );

  final int questionId;
  final bool isGraded;
  final bool isCorrect;
  final double score;
  final double maxScore;
  final String? answer;
  final String? analysis;
  final String? knowledgePoints;
  final String? moduleName;

  List<String> get knowledgePointList => seSplitTags(knowledgePoints);
}

class SeExamSection {
  const SeExamSection({
    required this.paperType,
    required this.paperTypeName,
    required this.score,
    required this.maxScore,
    required this.passed,
    required this.pending,
  });

  factory SeExamSection.fromJson(Map<String, dynamic> json) => SeExamSection(
    paperType: seAsInt(json['PaperType']),
    paperTypeName: seAsString(json['PaperTypeName']),
    score: seAsDouble(json['Score']),
    maxScore: seAsDouble(json['MaxScore']),
    passed: seAsBool(json['Passed']),
    pending: seAsBool(json['Pending']),
  );

  final int paperType;
  final String paperTypeName;
  final double score;
  final double maxScore;
  final bool passed;
  final bool pending;
}

class SeExamRecord {
  const SeExamRecord({
    required this.questionId,
    required this.paperType,
    required this.questionType,
    required this.stemPreview,
    required this.isCorrect,
    required this.score,
    required this.maxScore,
    this.parentId,
    this.userAnswer,
    this.answer,
    this.analysis,
    this.knowledgePoints,
    this.moduleName,
  });

  factory SeExamRecord.fromJson(Map<String, dynamic> json) => SeExamRecord(
    questionId: seAsInt(json['QuestionId']),
    parentId: seAsNullableInt(json['ParentId']),
    paperType: seAsInt(json['PaperType']),
    questionType: seAsInt(json['QuestionType']),
    stemPreview: seAsString(json['StemPreview']),
    userAnswer: seAsNullableString(json['UserAnswer']),
    isCorrect: seAsBool(json['IsCorrect']),
    score: seAsDouble(json['Score']),
    maxScore: seAsDouble(json['MaxScore']),
    answer: seAsNullableString(json['Answer']),
    analysis: seAsNullableString(json['Analysis']),
    knowledgePoints: seAsNullableString(json['KnowledgePoints']),
    moduleName: seAsNullableString(json['ModuleName']),
  );

  final int questionId;
  final int? parentId;
  final int paperType;
  final int questionType;
  final String stemPreview;
  final String? userAnswer;
  final bool isCorrect;
  final double score;
  final double maxScore;
  final String? answer;
  final String? analysis;
  final String? knowledgePoints;
  final String? moduleName;

  List<String> get knowledgePointList => seSplitTags(knowledgePoints);
}

class SeExamResult {
  const SeExamResult({
    required this.batchNo,
    required this.subjectCode,
    required this.practiceMode,
    required this.submitted,
    required this.totalScore,
    required this.maxScore,
    required this.sections,
    required this.records,
    this.submittedAt,
  });

  factory SeExamResult.fromJson(Map<String, dynamic> json) => SeExamResult(
    batchNo: seAsString(json['BatchNo']),
    subjectCode: seAsString(json['SubjectCode']),
    practiceMode: seAsInt(json['PracticeMode']),
    submitted: seAsBool(json['Submitted']),
    totalScore: seAsDouble(json['TotalScore']),
    maxScore: seAsDouble(json['MaxScore']),
    submittedAt: seAsNullableString(json['SubmittedAt']),
    sections: <SeExamSection>[
      for (final Map<String, dynamic> item in seAsMapList(json['Sections']))
        SeExamSection.fromJson(item),
    ],
    records: <SeExamRecord>[
      for (final Map<String, dynamic> item in seAsMapList(json['Records']))
        SeExamRecord.fromJson(item),
    ],
  );

  final String batchNo;
  final String subjectCode;
  final int practiceMode;
  final bool submitted;
  final double totalScore;
  final double maxScore;
  final String? submittedAt;
  final List<SeExamSection> sections;
  final List<SeExamRecord> records;

  Map<int, List<SeExamRecord>> get recordsByPaperType {
    final Map<int, List<SeExamRecord>> grouped = <int, List<SeExamRecord>>{};
    for (final SeExamRecord record in records) {
      grouped.putIfAbsent(record.paperType, () => <SeExamRecord>[]).add(record);
    }
    return grouped;
  }
}

class SeWrongQuestion {
  const SeWrongQuestion({
    required this.id,
    required this.subjectCode,
    required this.questionId,
    required this.stemPreview,
    required this.questionType,
    required this.wrongCount,
    required this.isMastered,
    this.moduleName,
    this.knowledgePoints,
    this.lastWrongAt,
  });

  factory SeWrongQuestion.fromJson(Map<String, dynamic> json) => SeWrongQuestion(
    id: seAsInt(json['Id']),
    subjectCode: seAsString(json['SubjectCode']),
    questionId: seAsInt(json['QuestionId']),
    stemPreview: seAsString(json['StemPreview']),
    questionType: seAsInt(json['QuestionType']),
    moduleName: seAsNullableString(json['ModuleName']),
    knowledgePoints: seAsNullableString(json['KnowledgePoints']),
    wrongCount: seAsInt(json['WrongCount']),
    isMastered: seAsBool(json['IsMastered']),
    lastWrongAt: seAsNullableString(json['LastWrongAt']),
  );

  final int id;
  final String subjectCode;
  final int questionId;
  final String stemPreview;
  final int questionType;
  final String? moduleName;
  final String? knowledgePoints;
  final int wrongCount;
  final bool isMastered;
  final String? lastWrongAt;

  List<String> get knowledgePointList => seSplitTags(knowledgePoints);
}

class SeEssayListItem {
  const SeEssayListItem({
    required this.id,
    required this.questionId,
    required this.wordCount,
    required this.status,
    this.title,
    this.score,
    this.createdAt,
    this.updatedAt,
  });

  factory SeEssayListItem.fromJson(Map<String, dynamic> json) => SeEssayListItem(
    id: seAsInt(json['Id']),
    questionId: seAsInt(json['QuestionId']),
    title: seAsNullableString(json['Title']),
    wordCount: seAsInt(json['WordCount']),
    status: seAsInt(json['Status']),
    score: seAsNullableDouble(json['Score']),
    createdAt: seAsNullableString(json['CreatedAt']),
    updatedAt: seAsNullableString(json['UpdatedAt']),
  );

  final int id;
  final int questionId;
  final String? title;
  final int wordCount;
  final int status;
  final double? score;
  final String? createdAt;
  final String? updatedAt;
}

class SeEssayDetail {
  const SeEssayDetail({
    required this.id,
    required this.userId,
    required this.questionId,
    required this.wordCount,
    required this.status,
    this.batchNo,
    this.title,
    this.abstractText,
    this.content,
    this.score,
    this.reviewer,
    this.reviewComment,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
  });

  factory SeEssayDetail.fromJson(Map<String, dynamic> json) => SeEssayDetail(
    id: seAsInt(json['Id']),
    userId: seAsString(json['UserId']),
    questionId: seAsInt(json['QuestionId']),
    batchNo: seAsNullableString(json['BatchNo']),
    title: seAsNullableString(json['Title']),
    abstractText: seAsNullableString(json['Abstract']),
    content: seAsNullableString(json['Content']),
    wordCount: seAsInt(json['WordCount']),
    status: seAsInt(json['Status']),
    score: seAsNullableDouble(json['Score']),
    reviewer: seAsNullableString(json['Reviewer']),
    reviewComment: seAsNullableString(json['ReviewComment']),
    reviewedAt: seAsNullableString(json['ReviewedAt']),
    createdAt: seAsNullableString(json['CreatedAt']),
    updatedAt: seAsNullableString(json['UpdatedAt']),
  );

  final int id;
  final String userId;
  final int questionId;
  final String? batchNo;
  final String? title;
  final String? abstractText;
  final String? content;
  final int wordCount;
  final int status;
  final double? score;
  final String? reviewer;
  final String? reviewComment;
  final String? reviewedAt;
  final String? createdAt;
  final String? updatedAt;
}

class SePaged<T> {
  const SePaged({
    required this.total,
    required this.pageSize,
    required this.pages,
    required this.rows,
  });

  factory SePaged.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parser,
  ) =>
      SePaged<T>(
        total: seAsInt(json['Total']),
        pageSize: seAsInt(json['PageSize']),
        pages: seAsInt(json['Pages']),
        rows: <T>[
          for (final Map<String, dynamic> item in seAsMapList(json['Rows']))
            parser(item),
        ],
      );

  static SePaged<T> empty<T>() => SePaged<T>(
    total: 0,
    pageSize: 0,
    pages: 0,
    rows: <T>[],
  );

  final int total;
  final int pageSize;
  final int pages;
  final List<T> rows;
}

/// 本地持久化的模拟考试进度；仅保存可恢复所需的最小信息。
class SeMockExamSession {
  const SeMockExamSession({
    required this.userId,
    required this.subjectCode,
    required this.subjectName,
    required this.batchNo,
    required this.total,
    required this.index,
    this.essayId,
    this.startedAt,
  });

  factory SeMockExamSession.fromJson(Map<String, dynamic> json) =>
      SeMockExamSession(
        userId: seAsString(json['userId']),
        subjectCode: seAsString(json['subjectCode']),
        subjectName: seAsString(json['subjectName']),
        batchNo: seAsString(json['batchNo']),
        total: seAsInt(json['total']),
        index: seAsInt(json['index']),
        essayId: seAsNullableInt(json['essayId']),
        startedAt: seAsNullableString(json['startedAt']),
      );

  final String userId;
  final String subjectCode;
  final String subjectName;
  final String batchNo;
  final int total;
  final int index;
  final int? essayId;
  final String? startedAt;

  SeMockExamSession copyWith({int? index, int? essayId, int? total}) =>
      SeMockExamSession(
        userId: userId,
        subjectCode: subjectCode,
        subjectName: subjectName,
        batchNo: batchNo,
        total: total ?? this.total,
        index: index ?? this.index,
        essayId: essayId ?? this.essayId,
        startedAt: startedAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'userId': userId,
    'subjectCode': subjectCode,
    'subjectName': subjectName,
    'batchNo': batchNo,
    'total': total,
    'index': index,
    if (essayId != null) 'essayId': essayId,
    if (startedAt != null) 'startedAt': startedAt,
  };
}
