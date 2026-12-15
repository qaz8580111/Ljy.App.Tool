import 'package:flutter/services.dart';

/// 宿主原生桥接（iOS / Android 共用 Channel 名称）。
///
/// 约定：所有原生能力都通过本类收敛，业务模块不得自行创建 MethodChannel，
/// 避免 Channel 名称与参数格式失控。
class HostBridge {
  HostBridge([this._channel = const MethodChannel('com.ljy.app/host')]);

  final MethodChannel _channel;

  Future<T?> invoke<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      // 平台未实现时降级为 null，保证 Dart 侧可运行（例如单元测试 / 预览）。
      return null;
    } on PlatformException catch (error) {
      throw HostBridgeException(
        method: method,
        code: error.code,
        message: error.message,
      );
    }
  }

  /// 系统版本，例如 `18.2`。
  Future<String?> osVersion() => invoke<String>('getOsVersion');

  /// 触发系统轻触反馈（iOS UIImpactFeedbackGenerator）。
  Future<void> lightImpact() => invoke<void>('lightImpact');
}

class HostBridgeException implements Exception {
  const HostBridgeException({
    required this.method,
    required this.code,
    this.message,
  });

  final String method;
  final String code;
  final String? message;

  @override
  String toString() => 'HostBridgeException($method, $code, $message)';
}
