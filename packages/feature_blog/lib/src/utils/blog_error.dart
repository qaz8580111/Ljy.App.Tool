import '../data/blog_exceptions.dart';

/// 把任意异常转换成可直接展示的中文文案。
String blogErrorText(Object error) {
  if (error is BlogException) return error.message;
  return '操作失败，请稍后重试';
}
