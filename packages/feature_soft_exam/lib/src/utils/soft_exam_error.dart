import '../data/soft_exam_exceptions.dart';

/// 将任意异常转为可展示文案，避免页面到处写类型判断。
String seErrorText(Object error) {
  if (error is SoftExamException) return error.message;
  return '操作失败，请稍后重试';
}
