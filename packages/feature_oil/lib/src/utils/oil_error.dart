import '../data/oil_exceptions.dart';

/// 将任意异常转为可展示文案，避免页面到处写类型判断。
String oilErrorText(Object error) {
  if (error is OilException) return error.message;
  return '操作失败，请稍后重试';
}
