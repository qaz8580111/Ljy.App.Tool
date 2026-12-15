import 'models/soft_exam_knowledge_models.dart';
import 'models/soft_exam_models.dart';

/// 软考数据源契约；演示层只依赖该接口，便于替换实现与测试注入。
abstract interface class SoftExamApi {
  Future<List<SeSubject>> getSubjects();

  Future<List<SeModule>> getModules(String subjectCode);

  Future<List<SePracticeModeItem>> getPracticeModes();

  Future<SeQuestion?> getQuestionDetail(
    int questionId, {
    bool withAnswer = true,
    bool withChildren = true,
  });

  Future<SePracticeResult> startPractice({
    required String userId,
    required String subjectCode,
    required int practiceMode,
    int? questionCount,
    String? moduleCode,
    int? parentId,
  });

  Future<SeNextQuestionResult> getNextQuestion({
    required String userId,
    required String batchNo,
    required int index,
  });

  Future<SeSubmitAnswerResult?> submitAnswer({
    required String userId,
    required String batchNo,
    required int questionId,
    required int practiceMode,
    required String userAnswer,
  });

  Future<SeExamResult> submitExam({
    required String userId,
    required String batchNo,
  });

  Future<SeExamResult> getExamResult({
    required String userId,
    required String batchNo,
  });

  Future<SePaged<SeWrongQuestion>> getWrongQuestions({
    required String userId,
    String? subjectCode,
    bool? isMastered,
    int page = 1,
    int pageSize = 10,
  });

  Future<bool> operateWrongQuestion({
    required String userId,
    required int questionId,
    required int operateType,
  });

  Future<int> saveEssay({
    required String userId,
    required int questionId,
    required String title,
    required String abstractText,
    required String content,
    required int status,
    int? id,
    String? batchNo,
  });

  Future<SePaged<SeEssayListItem>> getEssays({
    required String userId,
    int? status,
    int page = 1,
    int pageSize = 10,
  });

  Future<SeEssayDetail?> getEssayDetail({
    required int id,
    required String userId,
  });

  /// 知识点章节列表（教材目录，按章节号升序）。
  Future<List<SeKnowledgeChapter>> getKnowledgeChapters(String subjectCode);

  /// 随机知识点：首次传 `seed = null` 与 `index = 0`，翻页回传上次的 seed。
  Future<SeKnowledgePointRandomResult> getRandomKnowledgePoint({
    required String subjectCode,
    String? chapterName,
    int? pointType,
    int? seed,
    int index = 0,
  });
}
