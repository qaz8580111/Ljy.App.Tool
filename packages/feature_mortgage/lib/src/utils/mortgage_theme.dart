import 'package:material_ui/material_ui.dart';

/// 房贷模块设计 Token：蓝调与记账（紫）、纪念日（青）区分开。
abstract final class MortgageColors {
  static const Color primary = Color(0xFF2F6BFF);
  static const Color primaryLight = Color(0xFF6AA6FF);

  /// 本息拆分配色：本金沿用主色（自己的钱），利息用暖橙（付出去的成本）。
  static const Color principal = primary;
  static const Color interest = Color(0xFFF0A63C);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[primary, primaryLight],
  );

  /// 头部渐变：比按钮更深，保证白色文字可读。
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF2B5CE6), Color(0xFF4C8DFF)],
  );

  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color fieldBg = Color(0xFFF6F8FC);
  static const Color divider = Color(0xFFEDF1F8);
  static const Color textMain = Color(0xFF1F2A44);
  static const Color textSub = Color(0xFF6B7A99);
  static const Color textHint = Color(0xFF9AA6BF);
  static const Color danger = Color(0xFFE5484D);
}

/// 间距。
abstract final class MortgageSpace {
  static const double pageH = 16;
  static const double cardPad = 18;
  static const double gapS = 8;
  static const double gapM = 12;
  static const double gapL = 18;
  static const double gapXL = 24;
}

/// 圆角 / 固定尺寸。
abstract final class MortgageSize {
  static const double radiusCard = 22;
  static const double radiusField = 14;
  static const double fieldH = 54;
  static const double buttonH = 52;
  static const double headerBottomRadius = 28;
}

/// 阴影：卡片沿用轻投影，输入框聚焦时再加强。
abstract final class MortgageShadows {
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x14203A6B), blurRadius: 20, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> field = <BoxShadow>[
    BoxShadow(color: Color(0x1A2F6BFF), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> button = <BoxShadow>[
    BoxShadow(color: Color(0x402F6BFF), blurRadius: 18, offset: Offset(0, 8)),
  ];
}
