/// 日期格式与月份分组工具。
///
/// 引入 intl 只为格式化日期成本过高，这里用固定格式满足接口与展示需求。
library;

/// 接口参数格式：`yyyy-MM-dd`。
String attendanceFormatDate(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// 月份展示文案：`2026年12月`。
String attendanceMonthLabel(DateTime date) => '${date.year}年${date.month}月';

/// 解析 `2026年12月`；无法解析时回落到 1970 年，仅用于排序。
DateTime attendanceParseMonthLabel(String label) {
  final Match? match = RegExp(r'(\d{4})\D+(\d{1,2})').firstMatch(label);
  if (match == null) return DateTime.fromMillisecondsSinceEpoch(0);
  return DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
  );
}
