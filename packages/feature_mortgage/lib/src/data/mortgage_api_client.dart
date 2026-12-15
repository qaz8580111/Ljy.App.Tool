import 'dart:async';
import 'dart:convert';

import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'mortgage_exceptions.dart';

/// 房贷统一 HTTP 客户端。
///
/// 与其它业务模块同一套规范：
/// - `baseUrl` 末尾带 `/`，`path` 不带前导 `/`，路径已实测；
/// - 该接口**返回纯文本**（`每月还[3674.66]元`），没有 `{Code,Data}` 信封；
/// - 该接口**不需要 `UserToken`**，因此这里不注入任何鉴权头；
/// - 404 / 400 分别给出针对性提示，避免把参数错误误报成网络异常。
class MortgageApiClient {
  MortgageApiClient({
    http.Client? client,
    String? baseUrl,
    String? apiPrefix,
  }) : _client = client ?? http.Client(),
       baseUrl = baseUrl ?? defaultBaseUrl,
       _apiPrefix = apiPrefix ?? const String.fromEnvironment(_prefixKey);

  static const String defaultBaseUrl = String.fromEnvironment('MORTGAGE_BASE_URL');
  static const String _prefixKey = 'MORTGAGE_API_PREFIX';
  final String _apiPrefix;

  /// 房贷计算接口的 POST 路径。
  String get calculatePath {
    final String prefix = requireApiRoutePrefix(
      _prefixKey,
      _apiPrefix,
      MortgageNetworkException.new,
    );
    return '$prefix/calhousemortage';
  }

  /// 单次计算属于轻量运算，15 秒足够。
  static const Duration requestTimeout = Duration(seconds: 15);

  final http.Client _client;
  final String baseUrl;

  /// 发送 JSON、读取纯文本响应。
  Future<String> postPlain(String path, {Object? body}) async {
    final Uri uri = _buildUri(path);
    final Map<String, String> headers = <String, String>{
      'Accept': 'text/plain, application/json',
    };
    String? payload;
    if (body != null) {
      payload = jsonEncode(body);
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }

    http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: payload)
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const MortgageTimeoutException();
    } on http.ClientException {
      throw const MortgageNetworkException();
    }

    final int status = response.statusCode;
    final String text = utf8.decode(response.bodyBytes, allowMalformed: true);
    _log(status);

    if (status == 404) throw const MortgageNotFoundException();
    if (status == 400) {
      throw const MortgageApiException(400, '参数不正确，请检查贷款信息后重试');
    }
    if (status < 200 || status >= 300) {
      throw MortgageApiException(status, '服务异常（$status），请稍后重试');
    }

    final String trimmed = text.trim();
    if (trimmed.isEmpty) throw const MortgageParseException();

    // 期数或利率为 0 时服务端会返回 NaN，必须在数据层拦下。
    if (trimmed.contains('NaN') || trimmed.contains('Infinity')) {
      throw const MortgageParseException('计算结果异常，请检查期数与年利率');
    }
    return trimmed;
  }

  Uri _buildUri(String path) {
    final String normalized = path.startsWith('/') ? path.substring(1) : path;
    final Uri? base = Uri.tryParse(baseUrl.trim());
    if (base == null || base.host.isEmpty ||
        (base.scheme != 'http' && base.scheme != 'https')) {
      throw const MortgageNetworkException(
        '请在 config.local.json 中设置有效的 MORTGAGE_BASE_URL，并使用 --dart-define-from-file 重新构建',
      );
    }
    return base.resolve(normalized);
  }

  void close() => _client.close();

  void _log(int status) {
    if (!kDebugMode) return;
    debugPrint('[mortgage] POST -> $status');
  }
}
