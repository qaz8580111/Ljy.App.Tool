import 'dart:async';
import 'dart:convert';

import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'oil_exceptions.dart';
import 'oil_json.dart';

/// 油价统一 HTTP 客户端：只处理传输、超时与 `{Code, Message, Data}` 解包。
///
/// 接口为匿名 GET，不注入 `UserToken`；时间字段保持服务端 PascalCase 原样读取。
class OilApiClient {
  OilApiClient({http.Client? client, String? baseUrl, String? apiPrefix})
    : _client = client ?? http.Client(),
      baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl),
      _apiPrefix = apiPrefix ?? const String.fromEnvironment(_prefixKey);

  static const String defaultBaseUrl = String.fromEnvironment('OIL_BASE_URL');
  static const String _prefixKey = 'OIL_API_PREFIX';

  /// 概览接口包含多张表的聚合查询，20 秒足够。
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String baseUrl;
  final String _apiPrefix;

  /// 概览接口路径：`{OIL_API_PREFIX}/GetOverview`，大小写与服务端保持一致。
  String get overviewPath {
    final String prefix = requireApiRoutePrefix(
      _prefixKey,
      _apiPrefix,
      OilNetworkException.new,
    );
    return '$prefix/GetOverview';
  }

  Future<Object?> getOverview() {
    final Uri uri = _buildUri(overviewPath);
    if (kDebugMode) {
      debugPrint('[oil] GET $uri');
    }
    return _send(() => _client.get(uri, headers: const <String, String>{
          'Accept': 'application/json',
        }));
  }

  void close() => _client.close();

  Future<Object?> _send(Future<http.Response> Function() request) async {
    try {
      final http.Response response = await request().timeout(requestTimeout);
      return _unwrap(response);
    } on TimeoutException {
      throw const OilTimeoutException();
    } on OilException {
      rethrow;
    } on http.ClientException {
      throw const OilNetworkException();
    } on Object {
      throw const OilNetworkException();
    }
  }

  Object? _unwrap(http.Response response) {
    final int status = response.statusCode;
    if (kDebugMode) {
      debugPrint('[oil] response -> $status');
    }

    Map<String, dynamic>? payload;
    try {
      payload = oilAsMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } on Object {
      payload = null;
    }

    if (payload == null) {
      if (status == 404) throw const OilNotFoundException();
      if (status >= 400) {
        throw OilApiException(status, '服务异常（$status），请稍后重试');
      }
      throw const OilParseException();
    }

    final int code = oilAsInt(payload['Code'], fallback: status);
    final String message = oilAsString(payload['Message']).trim();
    if (code == 200) return payload['Data'];

    if (code == 404) {
      throw OilApiException(404, message.isEmpty ? '请求的内容不存在' : message);
    }
    throw OilApiException(code, message.isEmpty ? '请求失败（$code）' : message);
  }

  Uri _buildUri(String path) {
    final Uri? base = Uri.tryParse(baseUrl);
    if (base == null ||
        base.host.isEmpty ||
        (base.scheme != 'http' && base.scheme != 'https')) {
      throw const OilNetworkException(
        '请在 config.local.json 中设置有效的 OIL_BASE_URL，并使用 --dart-define-from-file 重新构建',
      );
    }
    final String cleanPath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse('$baseUrl/$cleanPath');
  }

  static String _normalizeBaseUrl(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return value;
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }
}
