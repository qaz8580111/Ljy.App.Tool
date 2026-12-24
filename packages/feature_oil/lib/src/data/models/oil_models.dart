import '../oil_json.dart';

/// 单个工作日的预估油价趋势。
///
/// 注意：趋势值是「当日基价 + 当日涨跌」的预估油价（元/升），不是涨跌幅度；
/// 跨调价窗口时基价随调价更新，折线才连续可比。
class OilTrendPoint {
  const OilTrendPoint({
    required this.cycleDay,
    required this.publishDate,
    required this.direction,
    required this.price92,
    required this.price95,
  });

  factory OilTrendPoint.fromJson(Map<String, dynamic> json) {
    return OilTrendPoint(
      cycleDay: oilAsInt(json['CycleDay']),
      publishDate: oilParseDateTime(json['PublishDate']),
      direction: oilAsString(json['Direction']).trim(),
      price92: oilAsNullableDouble(json['Price92']),
      price95: oilAsNullableDouble(json['Price95']),
    );
  }

  /// 本轮第几个工作日（1-10）；跨轮次时可能重复。
  final int cycleDay;
  final DateTime? publishDate;
  final String direction;

  /// 预估 92 号汽油价格（元/升）。
  final double? price92;

  /// 预估 95 号汽油价格（元/升）。
  final double? price95;
}

/// 油价首页概览，字段与 `/api/AppOil/GetOverview` 的 Data 一一对应。
class OilOverview {
  const OilOverview({
    required this.region,
    required this.priceDate,
    required this.updateTimeText,
    required this.price92,
    required this.price95,
    required this.unit,
    required this.nextWindowDate,
    required this.nextWindowDateText,
    required this.nextWindowDeadline,
    required this.direction,
    required this.change92,
    required this.change95,
    required this.trend,
  });

  factory OilOverview.fromJson(Map<String, dynamic> json) {
    final List<OilTrendPoint> trend = <OilTrendPoint>[
      for (final Map<String, dynamic> item in oilAsMapList(json['Trend']))
        OilTrendPoint.fromJson(item),
    ]..sort(_compareTrendPoint);

    return OilOverview(
      region: oilAsString(json['Region']).trim(),
      priceDate: oilParseDateTime(json['PriceDate']),
      updateTimeText: oilAsString(json['UpdateTimeText']).trim(),
      price92: oilAsNullableDouble(json['Price92']),
      price95: oilAsNullableDouble(json['Price95']),
      unit: oilAsString(json['Unit']).trim(),
      nextWindowDate: oilParseDateTime(json['NextWindowDate']),
      nextWindowDateText: oilAsString(json['NextWindowDateText']).trim(),
      nextWindowDeadline: oilParseDateTime(json['NextWindowDeadline']),
      direction: oilAsString(json['Direction']).trim(),
      change92: oilAsNullableDouble(json['Change92']),
      change95: oilAsNullableDouble(json['Change95']),
      // 服务端按最近 10 个工作日返回；超出时保留最新的 10 条。
      trend: trend.length > 10 ? trend.sublist(trend.length - 10) : trend,
    );
  }

  /// 地区，如 `浙江杭州`。
  final String region;

  /// 价格对应的数据日期（当天无数据时服务端已回溯到最近有数据的一天）。
  final DateTime? priceDate;

  /// 更新时刻，`HH:mm`（服务端优先取 UpdateTime，无值回落到 CreateTime）。
  final String updateTimeText;

  final double? price92;
  final double? price95;

  /// 价格单位，服务端缺省时由端侧回落为 `元/升`。
  final String unit;

  /// 下一轮调价窗口日期（时间部分为 00:00:00）。
  final DateTime? nextWindowDate;

  /// 窗口日期展示文本，如 `2027年1月8日`。
  final String nextWindowDateText;

  /// 窗口截止时间（窗口日当日 24 时，即次日 00:00），倒计时的目标时间。
  final DateTime? nextWindowDeadline;

  /// 本轮预测方向：`上调` / `下调` / `搁浅`。
  final String direction;

  final double? change92;
  final double? change95;

  /// 最近 10 个工作日预估油价趋势（可跨调价窗口），按 PublishDate 升序。
  final List<OilTrendPoint> trend;

  String get displayUnit => unit.isEmpty ? '元/升' : unit;

  /// 倒计时目标：优先用服务端截止时间，缺失时按窗口日次日 00:00 兜底。
  DateTime? get countdownTarget =>
      nextWindowDeadline ?? nextWindowDate?.add(const Duration(days: 1));

  /// 趋势按发布日升序，日期缺失时回落到 CycleDay。
  static int _compareTrendPoint(OilTrendPoint a, OilTrendPoint b) {
    final DateTime? left = a.publishDate;
    final DateTime? right = b.publishDate;
    if (left != null && right != null) {
      final int byDate = left.compareTo(right);
      if (byDate != 0) return byDate;
    }
    return a.cycleDay.compareTo(b.cycleDay);
  }
}
