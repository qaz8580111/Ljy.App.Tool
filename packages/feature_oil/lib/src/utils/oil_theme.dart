import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 油价模块设计 Token：主色沿用全局品牌蓝，涨跌语义色独立定义。
abstract final class OilColors {
  static const Color primary = AppTheme.seed;
  static const Color primaryLight = Color(0xFF6AA6FF);

  /// 头部渐变：比主色更深，保证白色文字可读。
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF2B5CE6), Color(0xFF4C8DFF)],
  );

  /// 涨跌语义：与国内行情一致，上调红、下调绿、搁浅灰。
  static const Color up = Color(0xFFE5484D);
  static const Color down = Color(0xFF12946F);
  static const Color flat = Color(0xFF8A8A91);

  /// 趋势图 95 号汽油序列色，与 92 号品牌蓝区分。
  static const Color series95 = Color(0xFFF0A63C);

  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color fieldBg = Color(0xFFF6F8FC);
  static const Color divider = Color(0xFFEDF1F8);
  static const Color textMain = Color(0xFF1F2A44);
  static const Color textSub = Color(0xFF6B7A99);
  static const Color textHint = Color(0xFF9AA6BF);
}

/// 按预测方向取语义色。
Color oilDirectionColor(String direction) {
  return switch (direction.trim()) {
    '上调' => OilColors.up,
    '下调' => OilColors.down,
    _ => OilColors.flat,
  };
}

/// 间距。
abstract final class OilSpace {
  static const double pageH = 16;
  static const double cardPad = 18;
  static const double gapS = 8;
  static const double gapM = 12;
  static const double gapL = 16;
}

/// 圆角 / 固定尺寸。
abstract final class OilSize {
  static const double radiusCard = 22;
  static const double chartHeight = 216;
}

/// 阴影：主卡片沿用轻投影，与房贷模块保持同一视觉重量。
abstract final class OilShadows {
  static const List<BoxShadow> hero = <BoxShadow>[
    BoxShadow(color: Color(0x332F6BFF), blurRadius: 20, offset: Offset(0, 10)),
  ];
}
