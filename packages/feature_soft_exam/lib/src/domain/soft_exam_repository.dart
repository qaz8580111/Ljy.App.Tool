import 'package:business_api/business_api.dart';

import '../data/models/soft_exam_knowledge_models.dart';
import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_api.dart';
import '../data/soft_exam_exceptions.dart';

/// 领域仓储：统一注入当前用户 ID，页面与控制器不直接拼装用户上下文。
class SoftExamRepository {
  const SoftExamRepository({required this.api, required this.auth});

  final SoftExamApi api;
  final AuthService auth;

  String? get userId {
    final String? value = auth.userId?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  bool get isLoggedIn => userId != null;

  String get _requiredUserId {
    final String? value = userId;
    if (value == null) throw const SoftExamNotLoggedInException();
    return value;
  }

  Future<List<SeSubject>> getSubjects() => api.getSubjects();

  Future<List<SeModule>> getModules(String subjectCode) =>
      api.getModules(subjectCode);

  Future<List<SePracticeModeItem>> getPracticeModes() =>
      api.getPracticeModes();

  Future<SeQuestion?> getQuestionDetail(
    int questionId, {
    bool withAnswer = true,
    bool withChildren = true,
  }) => api.getQuestionDetail(
    questionId,
    withAnswer: withAnswer,
    withChildren: withChildren,
  );

  Future<SePracticeResult> startPractice({
    required String subjectCode,
    required int practiceMode,
    int? questionCount,
    String? moduleCode,
    int? parentId,
  }) => api.startPractice(
    userId: _requiredUserId,
    subjectCode: subjectCode,
    practiceMode: practiceMode,
    questionCount: questionCount,
    moduleCode: moduleCode,
    parentId: parentId,
  );

  Future<SeNextQuestionResult> getNextQuestion({
    required String batchNo,
    required int index,
  }) => api.getNextQuestion(
    userId: _requiredUserId,
    batchNo: batchNo,
    index: index,
  );

  Future<SeSubmitAnswerResult?> submitAnswer({
    required String batchNo,
    required int questionId,
    required int practiceMode,
    required String userAnswer,
  }) => api.submitAnswer(
    userId: _requiredUserId,
    batchNo: batchNo,
    questionId: questionId,
    practiceMode: practiceMode,
    userAnswer: userAnswer,
  );

  Future<SeExamResult> submitExam(String batchNo) =>
      api.submitExam(userId: _requiredUserId, batchNo: batchNo);

  Future<SeExamResult> getExamResult(String batchNo) =>
      api.getExamResult(userId: _requiredUserId, batchNo: batchNo);

  Future<SePaged<SeWrongQuestion>> getWrongQuestions({
    String? subjectCode,
    bool? isMastered,
    int page = 1,
    int pageSize = 10,
  }) => api.getWrongQuestions(
    userId: _requiredUserId,
    subjectCode: subjectCode,
    isMastered: isMastered,
    page: page,
    pageSize: pageSize,
  );

  Future<bool> operateWrongQuestion({
    required int questionId,
    required int operateType,
  }) => api.operateWrongQuestion(
    userId: _requiredUserId,
    questionId: questionId,
    operateType: operateType,
  );

  Future<int> saveEssay({
    required int questionId,
    required String title,
    required String abstractText,
    required String content,
    required int status,
    int? id,
    String? batchNo,
  }) => api.saveEssay(
    userId: _requiredUserId,
    questionId: questionId,
    title: title,
    abstractText: abstractText,
    content: content,
    status: status,
    id: id,
    batchNo: batchNo,
  );

  Future<SePaged<SeEssayListItem>> getEssays({
    int? status,
    int page = 1,
    int pageSize = 10,
  }) => api.getEssays(
    userId: _requiredUserId,
    status: status,
    page: page,
    pageSize: pageSize,
  );

  Future<SeEssayDetail?> getEssayDetail(int id) =>
      api.getEssayDetail(id: id, userId: _requiredUserId);

  Future<List<SeKnowledgeChapter>> getKnowledgeChapters(String subjectCode) =>
      api.getKnowledgeChapters(subjectCode);

  Future<SeKnowledgePointRandomResult> getRandomKnowledgePoint({
    required String subjectCode,
    String? chapterName,
    int? pointType,
    int? seed,
    int index = 0,
  }) => api.getRandomKnowledgePoint(
    subjectCode: subjectCode,
    chapterName: chapterName,
    pointType: pointType,
    seed: seed,
    index: index,
  );
}
