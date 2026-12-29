import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 直播模块设计 Token：沿用全局品牌蓝与页面分组底色，与油价等模块保持一致。
abstract final class LiveColors {
  static const Color primary = AppTheme.seed;
  static const Color bg = Color(0xFFF4F6FB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color fieldBg = Color(0xFFF6F8FC);
  static const Color divider = Color(0xFFEDF1F8);
  static const Color textMain = Color(0xFF1F2A44);
  static const Color textSub = Color(0xFF6B7A99);
  static const Color textHint = Color(0xFF9AA6BF);
  static const Color success = Color(0xFF12946F);
  static const Color danger = Color(0xFFE5484D);
  static const Color warning = Color(0xFFF0A63C);
  static const Color playerBg = Color(0xFF000000);
}

abstract final class LiveSpace {
  static const double pageH = 16;
  static const double cardPad = 16;
  static const double gapS = 8;
  static const double gapM = 12;
  static const double gapL = 16;
}

abstract final class LiveSize {
  static const double radiusCard = 16;
  static const double radiusField = 12;
}
