import '../data/models/oil_models.dart';

/// 地区展示裁剪：`浙江杭州` → `杭州`；直辖市与单地区保持原样。
///
/// 服务端 `Region` 为「省+市」拼接格式，标题只需展示城市名；
/// 若裁剪后为空（如 `北京`、`内蒙古`），回落到原始文案。
String oilDisplayRegion(String region) {
  final String text = region.trim();
  if (text.isEmpty) return '';
  const List<String> prefixes = <String>[
    '北京',
    '天津',
    '上海',
    '重庆',
    '河北',
    '山西',
    '辽宁',
    '吉林',
    '黑龙江',
    '江苏',
    '浙江',
    '安徽',
    '福建',
    '江西',
    '山东',
    '河南',
    '湖北',
    '湖南',
    '广东',
    '海南',
    '四川',
    '贵州',
    '云南',
    '陕西',
    '甘肃',
    '青海',
    '台湾',
    '内蒙古',
    '广西',
    '西藏',
    '宁夏',
    '新疆',
    '香港',
    '澳门',
  ];
  for (final String prefix in prefixes) {
    if (!text.startsWith(prefix)) continue;
    String rest = text.substring(prefix.length);
    // 兼容「浙江省杭州市」「广东省深圳」等写法，只剥离一次行政区后缀。
    rest = rest.replaceFirst(
      RegExp(r'^(壮族自治区|回族自治区|维吾尔自治区|特别行政区|自治区|省|市)'),
      '',
    );
    return rest.length >= 2 ? rest : text;
  }
  return text;
}

/// 价格展示：保留两位小数，空值显示 `--`。
String oilFormatPrice(double? value) {
  if (value == null) return '--';
  return value.toStringAsFixed(2);
}

/// 涨跌幅度展示：保留符号与两位小数，空值显示 `--`。
///
/// 服务端负数自带 `-`，正数补 `+`；四舍五入后为 0 时统一显示 `0.00`。
String oilFormatChange(double? value) {
  if (value == null) return '--';
  final String text = value.toStringAsFixed(2);
  if (text == '-0.00' || text == '0.00') return '0.00';
  return text.startsWith('-') ? text : '+$text';
}

/// 预测方向箭头：下调 ↓、上调 ↑、搁浅 →。
String oilDirectionArrow(String direction) {
  return switch (direction.trim()) {
    '下调' => '↓',
    '上调' => '↑',
    '搁浅' => '→',
    _ => '',
  };
}

/// 预测方向文案：缺失时显示 `待公布`。
String oilDirectionLabel(String direction) {
  final String text = direction.trim();
  return text.isEmpty ? '待公布' : text;
}

/// 更新时刻展示：服务端 `UpdateTimeText` 为空时显示 `--:--`。
String oilUpdateTimeText(String raw) {
  final String text = raw.trim();
  return text.isEmpty ? '--:--' : text;
}

/// 调价窗口完整文案：`2027年1月8日 24时`；缺失时显示 `待公布`。
///
/// 优先使用服务端 `NextWindowDateText`，为空时用 `NextWindowDate` 兜底拼装。
String oilWindowLabel(OilOverview overview) {
  String dateText = overview.nextWindowDateText.trim();
  if (dateText.isEmpty) {
    final DateTime? date = overview.nextWindowDate;
    if (date != null) {
      dateText = '${date.year}年${date.month}月${date.day}日';
    }
  }
  return dateText.isEmpty ? '待公布' : '$dateText 24时';
}

/// 趋势图横轴日期标签：`MM-dd`（如 `12-24`）；日期缺失时显示 `--`。
///
/// 趋势列表是最近 10 个工作日的预估油价，按日期标注比「第 N 个工作日」更准确，
/// 跨调价窗口时 CycleDay 可能重复，也不适合作为横轴。
String oilTrendAxisLabel(OilTrendPoint point) {
  final DateTime? date = point.publishDate;
  if (date == null) return '--';
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '$month-$day';
}

/// 趋势图提示框标题：`12月24日 · 下调`；日期缺失时回落为 `油价预测`。
String oilTrendTooltipTitle(OilTrendPoint point) {
  final DateTime? date = point.publishDate;
  final String base = date == null ? '油价预测' : '${date.month}月${date.day}日';
  final String direction = point.direction.trim();
  return direction.isEmpty ? base : '$base · $direction';
}

/// 数据日期短文本，如 `12月21日`，用于当天无数据回溯时标注来源日期。
String oilFormatShortDate(DateTime date) => '${date.month}月${date.day}日';

bool oilIsSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
