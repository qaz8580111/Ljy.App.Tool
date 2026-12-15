import 'package:flutter/widgets.dart';

import '../../data/models/reader_config.dart';

/// 阅读器配色：4 套主题对应背景、正文、次要文字与分隔线。
@immutable
class ReaderPalette {
  const ReaderPalette({
    required this.background,
    required this.foreground,
    required this.secondary,
    required this.divider,
    required this.menuBackground,
    required this.isDark,
  });

  factory ReaderPalette.of(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.white:
        return const ReaderPalette(
          background: Color(0xFFF7F7F5),
          foreground: Color(0xFF2B2B2E),
          secondary: Color(0xFF8A8A91),
          divider: Color(0x14000000),
          menuBackground: Color(0xFFFFFFFF),
          isDark: false,
        );
      case ReaderThemeMode.sepia:
        return const ReaderPalette(
          background: Color(0xFFF5EBD6),
          foreground: Color(0xFF4A3B2A),
          secondary: Color(0xFF95856F),
          divider: Color(0x1A4A3B2A),
          menuBackground: Color(0xFFFBF3E3),
          isDark: false,
        );
      case ReaderThemeMode.green:
        return const ReaderPalette(
          background: Color(0xFFDCE6DA),
          foreground: Color(0xFF2F3B2F),
          secondary: Color(0xFF6E7B6E),
          divider: Color(0x1A2F3B2F),
          menuBackground: Color(0xFFE8F0E6),
          isDark: false,
        );
      case ReaderThemeMode.dark:
        return const ReaderPalette(
          background: Color(0xFF15161A),
          foreground: Color(0xFFB9BCC4),
          secondary: Color(0xFF6E7280),
          divider: Color(0x1FFFFFFF),
          menuBackground: Color(0xFF1E2026),
          isDark: true,
        );
    }
  }

  final Color background;
  final Color foreground;
  final Color secondary;
  final Color divider;
  final Color menuBackground;
  final bool isDark;
}

/// 正文样式：分页与渲染必须使用同一份样式，否则页码会漂移。
TextStyle readerReadingStyle(ReaderConfig config, ReaderPalette palette) {
  return TextStyle(
    fontSize: config.fontSize,
    height: config.lineHeight,
    color: palette.foreground,
    letterSpacing: 0.2,
  );
}
