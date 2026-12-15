import 'package:flutter/foundation.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_session_store.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';

/// 模拟考试状态机：按 79 题顺序作答，支持跳题与本地断点恢复。
class MockExamController extends ChangeNotifier {
  MockExamController({
    required this.repository,
    required this.store,
    required this.subjectCode,
    required this.subjectName,
    this.resumeSession,
  });

  final SoftExamRepository repository;
  final SoftExamSessionStore store;
  final String subjectCode;
  final String subjectName;
  final SeMockExamSession? resumeSession;

  bool _disposed = false;
  bool loading = true;
  bool loadingNext = false;
  bool submitting = false;
  String? error;
  String? submitError;

  String? batchNo;
  int total = 0;
  int index = 0;
  SeQuestion? question;
  int? essayId;

  final Map<int, String> answers = <int, String>{};
  final Set<int> answeredIndexes = <int>{};

  String? _startedAt;

  int get answeredCount => answeredIndexes.length;

  String get sectionLabel {
    final SeQuestion? current = question;
    if (current != null && current.paperType > 0) {
      return SePaperType.label(current.paperType);
    }
    if (index < 75) return '综合知识';
    if (index < 78) return '案例分析';
    return '论文';
  }

  bool isAnswered(int targetIndex) => answeredIndexes.contains(targetIndex);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    final SeMockExamSession? resume = resumeSession;
    if (resume != null) {
      batchNo = resume.batchNo;
      total = resume.total;
      index = resume.index;
      essayId = resume.essayId;
      _startedAt = resume.startedAt;
      await _load(resume.index, firstLoad: true);
      return;
    }

    loading = true;
    error = null;
    _notify();
    try {
      final SePracticeResult result = await repository.startPractice(
        subjectCode: subjectCode,
        practiceMode: SePracticeMode.mockExam,
      );
      batchNo = result.batchNo;
      total = result.total;
      index = result.index;
      question = result.question;
      _startedAt = DateTime.now().toIso8601String();
      if (question == null) {
        error = '试卷生成失败，请稍后重试';
      } else {
        await _persist();
      }
    } on Object catch (exception) {
      error = seErrorText(exception);
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> _load(int targetIndex, {bool firstLoad = false}) async {
    final String? currentBatch = batchNo;
    if (currentBatch == null) {
      error = '考试批次不存在';
      loading = false;
      _notify();
      return;
    }

    if (firstLoad) {
      loading = true;
    } else {
      loadingNext = true;
    }
    error = null;
    _notify();
    try {
      final SeNextQuestionResult result = await repository.getNextQuestion(
        batchNo: currentBatch,
        index: targetIndex,
      );
      index = result.index;
      total = result.total > 0 ? result.total : total;
      question = result.question;
      if (question == null) {
        error = result.finished ? '考试已结束，请交卷查看成绩' : '题目加载失败';
      } else {
        await _persist();
      }
    } on Object catch (exception) {
      error = seErrorText(exception);
    } finally {
      loading = false;
      loadingNext = false;
      _notify();
    }
  }

  Future<String?> goToIndex(int targetIndex) async {
    if (targetIndex < 0 || targetIndex >= total) return null;
    await _load(targetIndex);
    return error;
  }

  Future<String?> saveAnswer(SeQuestion target, String answer) async {
    final String? currentBatch = batchNo;
    if (currentBatch == null) return '考试批次不存在';
    if (submitting) return null;

    submitting = true;
    _notify();
    try {
      await repository.submitAnswer(
        batchNo: currentBatch,
        questionId: target.id,
        practiceMode: SePracticeMode.mockExam,
        userAnswer: answer,
      );
      answers[target.id] = answer;
      _markCurrentAnswered();
      await _persist();
      return null;
    } on Object catch (exception) {
      return seErrorText(exception);
    } finally {
      submitting = false;
      _notify();
    }
  }

  /// 论文保存成功后同步 essayId，并持久化断点。
  Future<void> onEssaySaved(int id, int status) async {
    essayId = id;
    if (status == SeEssayStatus.submitted) {
      answeredIndexes.add(index);
    }
    await _persist();
    _notify();
  }

  void _markCurrentAnswered() {
    final SeQuestion? current = question;
    if (current == null) return;
    if (current.isCaseGroup) {
      final bool allAnswered = current.children.isNotEmpty &&
          current.children
              .every((SeQuestion child) => answers.containsKey(child.id));
      if (allAnswered) answeredIndexes.add(index);
    } else {
      answeredIndexes.add(index);
    }
  }

  Future<SeExamResult?> submitExam() async {
    final String? currentBatch = batchNo;
    if (currentBatch == null) return null;
    submitting = true;
    submitError = null;
    _notify();
    try {
      final SeExamResult result = await repository.submitExam(currentBatch);
      await store.clear();
      return result;
    } on Object catch (exception) {
      submitError = seErrorText(exception);
      return null;
    } finally {
      submitting = false;
      _notify();
    }
  }

  Future<void> _persist() async {
    final String? userId = repository.userId;
    final String? currentBatch = batchNo;
    if (userId == null || currentBatch == null) return;
    await store.save(
      SeMockExamSession(
        userId: userId,
        subjectCode: subjectCode,
        subjectName: subjectName,
        batchNo: currentBatch,
        total: total,
        index: index,
        essayId: essayId,
        startedAt: _startedAt,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
