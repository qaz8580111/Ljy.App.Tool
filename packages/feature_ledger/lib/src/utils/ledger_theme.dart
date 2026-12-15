import 'package:material_ui/material_ui.dart';

/// 记账模块设计 Token：颜色统一在这里定义，页面不写「魔法色值」。
abstract final class LedgerColors {
  /// 品牌主色（紫）。
  static const Color primary = Color(0xFF6B47F5);

  /// 渐变终点。
  static const Color primaryLight = Color(0xFF8A6AFF);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[primary, primaryLight],
  );

  /// 支出 / 负数 / 删除确认文字。
  static const Color expense = Color(0xFFFF6B6B);

  /// 收入 / 结余。
  static const Color income = Color(0xFF4ECDC4);

  /// 左滑删除按钮底色。
  static const Color danger = Color(0xFFFF4D4F);

  /// 键盘「删除」键。
  static const Color keyDeleteBg = Color(0xFFE95656);

  static const Color bg = Color(0xFFF5F5F5);
  static const Color card = Color(0xFFFFFFFF);
  static const Color divider = Color(0xFFF0F0F0);
  static const Color textPrimary = Color(0xFF333333);
  static const Color textSecondary = Color(0xFF666666);
  static const Color textHint = Color(0xFF999999);
  static const Color keyBg = Color(0xFFF5F5F5);
  static const Color mask = Color(0x80000000);

  /// 金额配色：支出红、收入绿。
  static Color amount(bool isExpense) => isExpense ? expense : income;
}

/// 间距 / 圆角。
abstract final class LedgerSpace {
  static const double pageH = 15;
  static const double cardPad = 15;
  static const double gapS = 5;
  static const double gapM = 10;
  static const double gapL = 15;
  static const double radiusS = 6;
  static const double radiusM = 8;
  static const double radiusL = 10;
}

/// 固定尺寸。
abstract final class LedgerSize {
  static const double headerH = 44;
  static const double navBarH = 60;
  static const double recordRowH = 56;
  static const double recordIcon = 32;
  static const double categoryIcon = 40;
  static const double keyH = 40;
  static const double swipeWidth = 60;
}

/// 阴影：卡片 / 弹出面板 / 底部导航 / 键盘容器。
abstract final class LedgerShadows {
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 0.5)),
  ];

  static const List<BoxShadow> panel = <BoxShadow>[
    BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 2)),
  ];

  static const List<BoxShadow> navBar = <BoxShadow>[
    BoxShadow(color: Color(0x0D000000), blurRadius: 5, offset: Offset(0, -1)),
  ];

  static const List<BoxShadow> keyboard = <BoxShadow>[
    BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, -1)),
  ];
}

/// 整屏宽度相关的尺寸（柱状图、键盘键宽）才需要按设计稿宽度换算。
double ledgerRpx(BuildContext context, double value) =>
    value * MediaQuery.sizeOf(context).width / 750;
