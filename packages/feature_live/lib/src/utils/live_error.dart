import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

/// 模块内业务异常：携带可直接展示的中文文案。
class LiveException implements Exception {
  const LiveException(this.message);

  final String message;

  @override
  String toString() => 'LiveException: $message';
}

/// 统一错误文案映射，避免页面各自拼提示。
String liveErrorText(Object error) {
  if (error is LiveException) return error.message;
  if (error is TimeoutException) return '请求超时，请检查网络后重试';
  final String text = error.toString().toLowerCase();
  if (text.contains('handshake') || text.contains('certificate')) {
    return '站点连接被中断（TLS 握手失败），请检查网络或换一个站点';
  }
  if (text.contains('failed host lookup') ||
      text.contains('nodename') ||
      text.contains('name or service not known')) {
    return '域名解析失败，请确认地址是否正确';
  }
  if (error is http.ClientException) {
    if (kIsWeb) {
      return '浏览器跨域受限：请先在项目根目录运行本地代理 '
          'dart run packages/feature_live/tool/live_dev_proxy.dart';
    }
    return '网络连接失败，请检查网络后重试';
  }
  if (text.contains('socket') || text.contains('network')) {
    return '网络连接失败，请检查网络后重试';
  }
  if (text.contains('format')) return '页面解析失败，请确认地址是否正确';
  return '操作失败，请稍后重试';
}
