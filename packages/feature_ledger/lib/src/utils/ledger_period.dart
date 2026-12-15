import 'ledger_date_utils.dart';

/// 图表页的时间范围：查询参数、文案、柱高换算参数都在这里定义。
enum LedgerTimeRange {
  week('周', 'week', 20),
  month('月', 'month', 200),
  year('年', 'year', 2000),
  total('总', 'total', 100);

  const LedgerTimeRange(this.label, this.queryType, this.divisor);

  final String label;
  final String queryType;

  /// 柱高换算除数，与接口数据量级约定一致。
  final double divisor;
}

/// 一次统计查询的区间与标题。
class LedgerPeriod {
  const LedgerPeriod({
    required this.range,
    required this.sdate,
    required this.edate,
    required this.label,
  });

  final LedgerTimeRange range;
  final String sdate;
  final String edate;

  /// 例如 `12月`、`2026年12月`、`全部`。
  final String label;
}

/// 默认区间：周为近 7 天，月为当月 1 日至今，年为 1 月 1 日至今。
///
/// 这里刻意使用本地时间手写格式化，避免 `toISOString()` 在东八区偏移一天。
LedgerPeriod ledgerPeriodOf(LedgerTimeRange range, {DateTime? anchor}) {
  final DateTime now = anchor ?? DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);

  switch (range) {
    case LedgerTimeRange.week:
      final DateTime start = today.subtract(const Duration(days: 6));
      return LedgerPeriod(
        range: range,
        sdate: ledgerFormatDate(start),
        edate: ledgerFormatDate(today),
        label:
            '${_two(start.month)}/${_two(start.day)}'
            '-${_two(today.month)}/${_two(today.day)}',
      );
    case LedgerTimeRange.month:
      final DateTime start = DateTime(today.year, today.month);
      return LedgerPeriod(
        range: range,
        sdate: ledgerFormatDate(start),
        edate: ledgerFormatDate(today),
        label: '${today.month}月',
      );
    case LedgerTimeRange.year:
      final DateTime start = DateTime(today.year);
      return LedgerPeriod(
        range: range,
        sdate: ledgerFormatDate(start),
        edate: ledgerFormatDate(today),
        label: '${today.year}年',
      );
    case LedgerTimeRange.total:
      return LedgerPeriod(
        range: range,
        sdate: '2000-01-01',
        edate: ledgerFormatDate(today),
        label: '全部',
      );
  }
}

/// 点击某根柱子：用它代表的时间点反算统计区间；解析失败返回 null（不重拉）。
LedgerPeriod? ledgerPeriodFromKey(
  LedgerTimeRange range,
  String key, {
  DateTime? now,
}) {
  if (range == LedgerTimeRange.total) return null;

  // 周柱的 key 是区间（`12/07-12/13`），没有单独的日期可解析。
  if (range == LedgerTimeRange.week) {
    final DateTime? end = ledgerParseWeekKeyEnd(key, now: now);
    if (end == null) return null;
    return LedgerPeriod(
      range: range,
      sdate: ledgerFormatDate(end.subtract(const Duration(days: 6))),
      edate: ledgerFormatDate(end),
      label: key.trim(),
    );
  }

  final DateTime? date = ledgerParsePeriodKey(key, now: now);
  if (date == null) return null;

  switch (range) {
    case LedgerTimeRange.month:
      final DateTime end = DateTime(date.year, date.month + 1, 0);
      return LedgerPeriod(
        range: range,
        sdate: ledgerFormatDate(DateTime(date.year, date.month)),
        edate: ledgerFormatDate(end),
        label: '${date.month}月',
      );
    case LedgerTimeRange.year:
      return LedgerPeriod(
        range: range,
        sdate: ledgerFormatDate(DateTime(date.year)),
        edate: ledgerFormatDate(DateTime(date.year, 12, 31)),
        label: '${date.year}年',
      );
    case LedgerTimeRange.week:
    case LedgerTimeRange.total:
      return null;
  }
}

/// 解析后端的周区间 key：`12/07-12/13`，返回该周的结束日。
DateTime? ledgerParseWeekKeyEnd(String raw, {DateTime? now}) {
  final RegExpMatch? match = RegExp(
    r'^(\d{1,2})/(\d{1,2})-(\d{1,2})/(\d{1,2})$',
  ).firstMatch(raw.trim());
  if (match == null) return null;
  final DateTime today = now ?? DateTime.now();
  final int endMonth = int.parse(match.group(3)!);
  final int endDay = int.parse(match.group(4)!);
  DateTime end = DateTime(today.year, endMonth, endDay);
  // 跨年周（例如 1 月初的 12/29-01/04）需要回退一年。
  if (end.difference(DateTime(today.year, today.month, today.day)).inDays > 7) {
    end = DateTime(today.year - 1, endMonth, endDay);
  }
  return end;
}

/// 兼容后端的多种时间格式：`yyyy-MM-dd`、`MM-dd`、`MM/dd`、`yyyy年MM月`、`MM月`、`yyyy年`。
DateTime? ledgerParsePeriodKey(String raw, {DateTime? now}) {
  final String key = raw.trim();
  if (key.isEmpty) return null;
  final DateTime today = now ?? DateTime.now();

  final RegExpMatch? ymd = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$')
      .firstMatch(key);
  if (ymd != null) {
    return DateTime(
      int.parse(ymd.group(1)!),
      int.parse(ymd.group(2)!),
      int.parse(ymd.group(3)!),
    );
  }

  final RegExpMatch? md = RegExp(r'^(\d{1,2})[-/](\d{1,2})$').firstMatch(key);
  if (md != null) {
    return DateTime(
      today.year,
      int.parse(md.group(1)!),
      int.parse(md.group(2)!),
    );
  }

  final RegExpMatch? ym = RegExp(r'^(\d{4})年(\d{1,2})月$').firstMatch(key);
  if (ym != null) {
    return DateTime(int.parse(ym.group(1)!), int.parse(ym.group(2)!));
  }

  final RegExpMatch? m = RegExp(r'^(\d{1,2})月$').firstMatch(key);
  if (m != null) {
    return DateTime(today.year, int.parse(m.group(1)!));
  }

  final RegExpMatch? y = RegExp(r'^(\d{4})年$').firstMatch(key);
  if (y != null) {
    return DateTime(int.parse(y.group(1)!));
  }
  return null;
}

String _two(int value) => value.toString().padLeft(2, '0');
