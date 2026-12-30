import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../utils/live_error.dart';
import '../../utils/stream_url_utils.dart';

/// 统一请求入口：
/// - iOS / Android / 桌面端直接请求目标站点；
/// - Web 预览受浏览器跨域（CORS）限制，自动改走本地开发代理：
///   `dart run packages/feature_live/tool/live_dev_proxy.dart`。
class LiveFetcher {
  LiveFetcher({
    http.Client Function()? clientFactory,
    String? proxyBase,
    this.timeout = const Duration(seconds: 12),
  }) : _clientFactory = clientFactory ?? http.Client.new,
       _proxyBase = proxyBase ?? kLiveProxyBase;

  /// 可通过 `--dart-define=LIVE_PROXY_BASE=http://127.0.0.1:8787` 覆盖。
  static const String kLiveProxyBase = String.fromEnvironment(
    'LIVE_PROXY_BASE',
    defaultValue: 'http://127.0.0.1:8787',
  );

  final http.Client Function() _clientFactory;
  final String _proxyBase;
  final Duration timeout;

  bool get _useProxy => kIsWeb && _proxyBase.isNotEmpty;

  /// 页面请求超时：Web 预览经代理回退无头浏览器渲染可能耗时较长，自动放宽到 40 秒。
  Duration pageTimeout([Duration? fallback]) {
    final Duration normal = fallback ?? timeout;
    if (_useProxy && normal < const Duration(seconds: 40)) {
      return const Duration(seconds: 40);
    }
    return normal;
  }

  Future<http.Response> get(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? referer,
    Duration? timeout,
  }) async {
    final Duration limit = timeout ?? this.timeout;
    final Map<String, String> merged = <String, String>{
      'User-Agent': kLiveUserAgent,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9',
      ...headers,
      if (referer != null && referer.isNotEmpty) 'Referer': referer,
    };
    final Uri target = _useProxy ? _proxyUri(uri, referer, merged) : uri;
    final http.Client client = _clientFactory();
    try {
      final http.Response response = await client
          .get(target, headers: _useProxy ? const <String, String>{} : merged)
          .timeout(limit);
      if (_useProxy && response.statusCode == 502) {
        throw LiveException('本地代理无法访问目标站点（${uri.host}）');
      }
      return response;
    } on LiveException {
      rethrow;
    } on TimeoutException {
      throw const LiveException('请求超时，请检查网络后重试');
    } on Object catch (error) {
      if (kIsWeb) {
        final String message = error.toString();
        // 浏览器把「代理没启动」也表现为请求失败，这里先探测代理健康状态再给准确提示。
        if (error is http.ClientException || message.contains('XMLHttpRequest')) {
          final bool proxyAlive = await _checkProxyHealth(client);
          if (proxyAlive) {
            throw LiveException('获取 ${uri.host} 失败，请稍后重试');
          }
          throw const LiveException(
            '未连接到本地开发代理：请运行一键脚本 启动Web预览.bat 后重试',
          );
        }
      }
      throw LiveException(liveErrorText(error));
    } finally {
      client.close();
    }
  }

  /// Web 预览专项：判断本地开发代理是否仍在运行。
  Future<bool> _checkProxyHealth(http.Client client) async {
    if (!_useProxy) return false;
    try {
      final String base = _proxyBase.endsWith('/')
          ? _proxyBase.substring(0, _proxyBase.length - 1)
          : _proxyBase;
      final http.Response response = await client
          .get(Uri.parse('$base/health'))
          .timeout(const Duration(milliseconds: 1500));
      return response.statusCode == 200;
    } on Object {
      return false;
    }
  }

  Future<String> getText(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? referer,
    Duration? timeout,
  }) async {
    final http.Response response = await get(
      uri,
      headers: headers,
      referer: referer,
      timeout: timeout,
    );
    if (response.statusCode < 200 || response.statusCode >= 400) {
      throw LiveException('页面请求失败（${response.statusCode}）');
    }
    // 聚合站编码不统一，优先按 UTF-8 解码并容忍个别非法字节。
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// 仅探测响应状态码：拿到响应头即返回并主动断开连接，
  /// 避免直播流（如 FLV）持续输出导致等待完整响应体而超时误判。
  Future<int> probeStatus(
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? referer,
    Duration? timeout,
  }) async {
    final Duration limit = timeout ?? this.timeout;
    final Map<String, String> merged = <String, String>{
      'User-Agent': kLiveUserAgent,
      'Accept': '*/*',
      ...headers,
      if (referer != null && referer.isNotEmpty) 'Referer': referer,
    };
    final Uri target = _useProxy ? _proxyUri(uri, referer, merged) : uri;
    final http.Client client = _clientFactory();
    try {
      final http.Request request = http.Request('GET', target)
        ..followRedirects = true
        ..headers.addAll(_useProxy ? const <String, String>{} : merged);
      final http.StreamedResponse response = await client
          .send(request)
          .timeout(limit);
      unawaited(
        response.stream.listen(null).cancel().catchError((Object _) {}),
      );
      if (_useProxy && response.statusCode == 502) {
        throw LiveException('本地代理无法访问目标站点（${uri.host}）');
      }
      return response.statusCode;
    } on LiveException {
      rethrow;
    } on TimeoutException {
      throw const LiveException('请求超时，请检查网络后重试');
    } on Object catch (error) {
      throw LiveException(liveErrorText(error));
    } finally {
      client.close();
    }
  }

  Uri _proxyUri(Uri uri, String? referer, Map<String, String> headers) {
    final String base = _proxyBase.endsWith('/')
        ? _proxyBase.substring(0, _proxyBase.length - 1)
        : _proxyBase;
    final StringBuffer buffer = StringBuffer(
      '$base/?url=${Uri.encodeQueryComponent(uri.toString())}',
    );
    if (referer != null && referer.isNotEmpty) {
      buffer.write('&referer=${Uri.encodeQueryComponent(referer)}');
    }
    // 本地代理默认用移动 UA，站点需要桌面 UA 时透传给代理。
    final String userAgent = _userAgentOf(headers);
    if (userAgent.isNotEmpty && userAgent != kLiveUserAgent) {
      buffer.write('&ua=${Uri.encodeQueryComponent(userAgent)}');
    }
    return Uri.parse(buffer.toString());
  }

  static String _userAgentOf(Map<String, String> headers) {
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == 'user-agent') return entry.value.trim();
    }
    return '';
  }
}
