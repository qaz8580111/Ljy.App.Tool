import '../data/mortgage_exceptions.dart';

/// 把数据层异常收敛为可直接展示的中文提示。
String mortgageErrorMessage(Object error) {
  if (error is MortgageException) return error.message;
  return '计算失败，请稍后重试';
}
