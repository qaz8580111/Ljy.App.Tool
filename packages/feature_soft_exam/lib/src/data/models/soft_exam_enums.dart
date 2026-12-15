/// 软考服务端枚举字典：集中维护数值与中文文案，避免页面散落魔法数字。
abstract final class SePracticeMode {
  static const int comprehensive = 1;
  static const int caseAnalysis = 2;
  static const int essay = 3;
  static const int module = 4;
  static const int mockExam = 5;
  static const int wrongReview = 6;

  static const List<int> values = <int>[
    comprehensive,
    caseAnalysis,
    essay,
    module,
    mockExam,
    wrongReview,
  ];

  static bool isValid(int value) => values.contains(value);

  static String label(int value) => switch (value) {
    comprehensive => '综合知识',
    caseAnalysis => '案例分析',
    essay => '论文',
    module => '模块练习',
    mockExam => '模拟考试',
    wrongReview => '重温错题',
    _ => '练习',
  };
}

abstract final class SePaperType {
  static const int comprehensive = 1;
  static const int caseAnalysis = 2;
  static const int essay = 3;

  static String label(int value) => switch (value) {
    comprehensive => '综合知识',
    caseAnalysis => '案例分析',
    essay => '论文',
    _ => '试卷',
  };
}

abstract final class SeQuestionType {
  static const int caseGroup = 0;
  static const int singleChoice = 1;
  static const int multiChoice = 2;
  static const int judge = 3;
  static const int fillBlank = 4;
  static const int shortAnswer = 5;
  static const int essay = 6;

  static String label(int value) => switch (value) {
    caseGroup => '案例大题',
    singleChoice => '单选题',
    multiChoice => '多选题',
    judge => '判断题',
    fillBlank => '填空题',
    shortAnswer => '简答题',
    essay => '论文题',
    _ => '题目',
  };

  static bool isChoice(int value) =>
      value == singleChoice || value == multiChoice || value == judge;

  static bool isText(int value) => value == fillBlank || value == shortAnswer;
}

abstract final class SeDifficulty {
  static String label(int value) => switch (value) {
    1 => '简单',
    2 => '中等',
    3 => '困难',
    _ => '未标注',
  };
}

abstract final class SeEssayStatus {
  static const int draft = 1;
  static const int submitted = 2;
  static const int reviewed = 3;

  static String label(int value) => switch (value) {
    draft => '草稿',
    submitted => '已提交',
    reviewed => '已评分',
    _ => '未知',
  };
}

abstract final class SeWrongOperate {
  static const int mastered = 1;
  static const int remove = 2;
}

abstract final class SeExamSession {
  static String label(int value) => switch (value) {
    1 => '上半年',
    2 => '下半年',
    _ => '',
  };
}
