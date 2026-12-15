import 'package:flutter/foundation.dart';

import '../data/models/soft_exam_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';

/// 练习流程状态机：覆盖综合知识、案例分析、模块练习与错题重温。
class PracticeController extends ChangeNotifier {
  PracticeController({
    required this.repository,
    required this.subjectCode,
    required this.practiceMode,
    this.moduleCode,
    this.questionCount,
  });

  final SoftExamRepository repository;
  final String subjectCode;
  final int practiceMode;
  final String? moduleCode;
  final int? questionCount;

  bool _disposed = false;
  bool loading = true;
  bool loadingNext = false;
  bool submitting = false;
  bool finished = false;
  String? error;

  SePracticeResult? paper;
  SeQuestion? question;
  int index = 0;
  int total = 0;

  final Map<int, SeSubmitAnswerResult> results = <int, SeSubmitAnswerResult>{};

  String? get batchNo => paper?.batchNo;

  bool get isCaseGroup => question?.isCaseGroup ?? false;

  bool get currentAnswered {
    final SeQuestion? current = question;
    if (current == null) return false;
    if (current.isCaseGroup) {
      return current.children.isNotEmpty &&
          current.children.every((SeQuestion child) => results.containsKey(child.id));
    }
    return results.containsKey(current.id);
  }

  bool get canGoNext => currentAnswered;

  int get correctCount =>
      results.values.where((SeSubmitAnswerResult item) => item.isCorrect).length;

  int get wrongCount => results.values
      .where((SeSubmitAnswerResult item) => item.isGraded && !item.isCorrect)
      .length;

  int get answeredCount => results.length;

  double get earnedScore => results.values.fold<double>(
    0,
    (double sum, SeSubmitAnswerResult item) => sum + item.score,
  );

  double get maxScore => results.values.fold<double>(
    0,
    (double sum, SeSubmitAnswerResult item) => sum + item.maxScore,
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    loading = true;
    error = null;
    finished = false;
    paper = null;
    question = null;
    total = 0;
    index = 0;
    results.clear();
    _notify();

    try {
      final SePracticeResult result = await repository.startPractice(
        subjectCode: subjectCode,
        practiceMode: practiceMode,
        moduleCode: moduleCode,
        questionCount: questionCount,
      );
      paper = result;
      total = result.total;
      index = result.index;
      question = result.question;
      finished = result.finished || result.question == null;
    } on Object catch (exception) {
      error = seErrorText(exception);
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<String?> submit(SeQuestion target, String answer) async {
    final String? currentBatch = batchNo;
    if (currentBatch == null) return '练习批次不存在，请重新进入';
    if (submitting) return null;

    submitting = true;
    _notify();
    try {
      final SeSubmitAnswerResult? result = await repository.submitAnswer(
        batchNo: currentBatch,
        questionId: target.id,
        practiceMode: practiceMode,
        userAnswer: answer,
      );
      if (result == null) return '提交失败，请稍后重试';
      results[target.id] = result;
      return null;
    } on Object catch (exception) {
      return seErrorText(exception);
    } finally {
      submitting = false;
      _notify();
    }
  }

  Future<String?> next() async {
    final String? currentBatch = batchNo;
    if (currentBatch == null) return '练习批次不存在，请重新进入';
    if (!canGoNext) return null;

    if (index + 1 >= total) {
      finished = true;
      _notify();
      return null;
    }

    loadingNext = true;
    _notify();
    try {
      final SeNextQuestionResult result = await repository.getNextQuestion(
        batchNo: currentBatch,
        index: index + 1,
      );
      index = result.index;
      total = result.total > 0 ? result.total : total;
      question = result.question;
      finished = result.finished || result.question == null;
      return null;
    } on Object catch (exception) {
      return seErrorText(exception);
    } finally {
      loadingNext = false;
      _notify();
    }
  }

  Future<void> retry() => start();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
