import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warn, error }

abstract interface class AppLogger {
  void debug(String message, {String? tag});

  void info(String message, {String? tag});

  void warn(String message, {String? tag, Object? error, StackTrace? stackTrace});

  void error(String message, {String? tag, Object? error, StackTrace? stackTrace});
}

/// 默认实现：开发期输出到控制台，生产环境可在宿主层替换为上报实现。
class ConsoleAppLogger implements AppLogger {
  const ConsoleAppLogger({this.minLevel = LogLevel.debug});

  final LogLevel minLevel;

  @override
  void debug(String message, {String? tag}) => _write(LogLevel.debug, tag, message);

  @override
  void info(String message, {String? tag}) => _write(LogLevel.info, tag, message);

  @override
  void warn(String message, {String? tag, Object? error, StackTrace? stackTrace}) =>
      _write(LogLevel.warn, tag, message, error);

  @override
  void error(String message, {String? tag, Object? error, StackTrace? stackTrace}) =>
      _write(LogLevel.error, tag, message, error);

  void _write(LogLevel level, String? tag, String message, [Object? error]) {
    if (level.index < minLevel.index || (!kDebugMode && level == LogLevel.debug)) {
      return;
    }
    final buffer = StringBuffer('[${level.name.toUpperCase()}]')
      ..write(tag == null ? '' : '[$tag]')
      ..write(' $message');
    // 异常文本和堆栈可能包含请求数据，不写入控制台。
    if (error != null) {
      buffer.write(' | errorType: ${error.runtimeType}');
    }
    debugPrint(buffer.toString());
  }
}
