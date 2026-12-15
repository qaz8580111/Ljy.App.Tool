/// 记账模块的日期 / 时间格式化工具。
library;

String _two(int value) => value.toString().padLeft(2, '0');

/// `yyyy-MM`：月度统计与账本筛选的统一入参格式（必须带前导零）。
String ledgerFormatMonth(DateTime date) => '${date.year}-${_two(date.month)}';

/// `yyyy-MM-dd`：账单写入与查询的统一格式。
String ledgerFormatDate(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

/// 中文日期头部：`12月08日 周二`。
String ledgerFormatDayTitle(String rawDate) {
  final DateTime? date = DateTime.tryParse(rawDate);
  if (date == null) return rawDate;
  return '${_two(date.month)}月${_two(date.day)}日 ${ledgerWeekDay(date)}';
}

/// 中文星期。
String ledgerWeekDay(DateTime date) {
  const List<String> names = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return names[date.weekday - 1];
}

/// `CreateTime` 可能是 ISO 字符串，统一转成 `yyyy-MM-dd HH:mm:ss`。
String ledgerFormatDateTime(String raw) {
  final String text = raw.trim().replaceFirst('T', ' ');
  if (text.isEmpty) return '';
  return text.length > 19 ? text.substring(0, 19) : text;
}

/// 柱状图 X 轴标签：`2026-12-08 → 12-08`、`2026年12月 → 12月`，其余原样返回。
String ledgerFormatPeriodLabel(String key) {
  final String text = key.trim();
  if (text.isEmpty) return '';
  if (RegExp(r'^\d{4}年\d{1,2}月$').hasMatch(text)) {
    return text.replaceFirst(RegExp(r'^\d{4}年'), '');
  }
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    return text.substring(5);
  }
  return text;
}

/// 图表时间范围的起止日期（含首尾）。
({String sdate, String edate}) ledgerMonthRange(DateTime month) {
  final DateTime start = DateTime(month.year, month.month);
  final DateTime end = DateTime(month.year, month.month + 1, 0);
  return (sdate: ledgerFormatDate(start), edate: ledgerFormatDate(end));
}
