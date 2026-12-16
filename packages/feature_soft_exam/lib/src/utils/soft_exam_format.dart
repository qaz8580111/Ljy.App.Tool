/// 统一评分 / 时间展示规则。
library;

String seFormatScore(double? value) {
  if (value == null) return '--';
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(1);
}

String seFormatTime(String? raw) {
  final String text = raw?.trim() ?? '';
  if (text.isEmpty) return '--';
  return text.replaceFirst('T', ' ').split('.').first;
}
