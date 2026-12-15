import 'package:material_ui/material_ui.dart';

/// 纪念日模块设计 Token：颜色 / 间距 / 阴影统一在此定义。
abstract final class AnniversaryColors {
  /// 顶部渐变（135°）：#4FACFE → #00F2FE。
  static const Color gradientStart = Color(0xFF4FACFE);
  static const Color gradientEnd = Color(0xFF00F2FE);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[gradientStart, gradientEnd],
  );

  /// 天数大数字 / 强调色。
  static const Color accent = Color(0xFF4FACFE);

  /// 小字号强调色：比 [accent] 更深，保证白底可读性。
  static const Color accentDeep = Color(0xFF1E9BE8);

  /// 生日卡图标底色（暖色）。
  static const LinearGradient birthdayGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFB36B), Color(0xFFFF7A7A)],
  );

  /// 相恋卡图标底色（品牌色）。
  static const LinearGradient loveGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF6FD3FF), Color(0xFF4FACFE)],
  );

  static const Color bg = Color(0xFFF5F5F5);
  static const Color card = Color(0xFFFFFFFF);
  static const Color textMain = Color(0xFF333333);
  static const Color textSub = Color(0xFF666666);
  static const Color textHint = Color(0xFF999999);
  static const Color divider = Color(0xFFF0F0F0);

  /// 心动动画粒子色板（原版 7 色）。
  static const List<Color> heartPalette = <Color>[
    Color(0xFF87CEFA),
    Color(0xFF7CFC00),
    Color(0xFFADFF2F),
    Color(0xFFFF4500),
    Color(0xFF40E0D0),
    Color(0xFFFFC0CB),
    Color(0xFFDDA0DD),
  ];
}

/// 间距。
abstract final class AnniversarySpace {
  static const double pageH = 15;
  static const double pageV = 16;
  static const double cardPadV = 22;
  static const double cardPadH = 18;
  static const double gap = 14;
  static const double gapS = 12;
  static const double gapXS = 8;
}

/// 圆角 / 固定尺寸。
abstract final class AnniversarySize {
  static const double radiusMain = 20;
  static const double radiusSmall = 16;
  static const double gradientH = 236;
  static const double canvasH = 180;
  static const double cardShadowBlur = 18;
}

/// 卡片阴影：比原版更柔和，贴合 Flutter 的悬浮层次。
abstract final class AnniversaryShadows {
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: AnniversarySize.cardShadowBlur,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> chip = <BoxShadow>[
    BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2)),
  ];
}
