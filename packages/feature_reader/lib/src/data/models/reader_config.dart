import 'package:flutter/foundation.dart';

import '../reader_json.dart';

/// 阅读翻页模式。
enum ReaderPageMode { slide, scroll }

/// 阅读背景主题。
enum ReaderThemeMode { white, sepia, green, dark }

/// 阅读配置（本地持久化）。
///
/// 不含字体方案：系统字体名（Songti SC 等）只在 iOS 可用，其他平台会静默回落，
/// 而自带中文字体资源体积过大，因此正文统一使用系统默认字体。
@immutable
class ReaderConfig {
  const ReaderConfig({
    this.fontSize = 19,
    this.lineHeight = 1.8,
    this.pageMode = ReaderPageMode.slide,
    this.theme = ReaderThemeMode.white,
  });

  factory ReaderConfig.fromJson(Map<String, dynamic> json) {
    return const ReaderConfig().copyWith(
      fontSize: readerAsDouble(json['font_size'], fallback: 19),
      lineHeight: readerAsDouble(json['line_height'], fallback: 1.8),
      pageMode: ReaderPageMode.values.firstWhere(
        (ReaderPageMode mode) => mode.name == json['page_mode'],
        orElse: () => ReaderPageMode.slide,
      ),
      theme: ReaderThemeMode.values.firstWhere(
        (ReaderThemeMode mode) => mode.name == json['theme'],
        orElse: () => ReaderThemeMode.white,
      ),
    ).normalized();
  }

  static const double minFontSize = 16;
  static const double maxFontSize = 24;
  static const double minLineHeight = 1.4;
  static const double maxLineHeight = 2.2;

  final double fontSize;
  final double lineHeight;
  final ReaderPageMode pageMode;
  final ReaderThemeMode theme;

  ReaderConfig copyWith({
    double? fontSize,
    double? lineHeight,
    ReaderPageMode? pageMode,
    ReaderThemeMode? theme,
  }) {
    return ReaderConfig(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      pageMode: pageMode ?? this.pageMode,
      theme: theme ?? this.theme,
    );
  }

  ReaderConfig normalized() {
    return copyWith(
      fontSize: fontSize.clamp(minFontSize, maxFontSize).toDouble(),
      lineHeight: lineHeight.clamp(minLineHeight, maxLineHeight).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'font_size': fontSize,
      'line_height': lineHeight,
      'page_mode': pageMode.name,
      'theme': theme.name,
    };
  }
}
