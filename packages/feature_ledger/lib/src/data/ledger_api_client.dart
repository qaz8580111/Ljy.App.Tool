import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'ledger_exceptions.dart';

/// 记账统一 HTTP 客户端。
///
/// 与其他业务模块保持同一套规范：
/// - 路径全部经真实接口验证，`baseUrl` 末尾带 `/`，`path` 不带前导 `/`；
/// - 兼容「有信封」（`{Code, Message, Data}`）与「无信封」两种返回；
/// - 404 单独提示，避免把「App 版本旧」误报成网络错误；
/// - Debug 打印请求日志，便于区分路由 404 与接口 404。
class LedgerApiClient {
  LedgerApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? defaultBaseUrl;

  static const String defaultBaseUrl = String.fromEnvironment('LEDGER_BASE_URL');

  /// 静态资源与接口不在同一域名：接口域名下没有 `/public` 资源。
  static const String assetBaseUrl = String.fromEnvironment('LEDGER_ASSET_BASE_URL');

  /// 记账接口均为轻量查询 / 单条写入，20 秒足够。
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String baseUrl;

  Future<Object?> get(
    String path, {
    Map<String, String>? query,
    String? token,
  }) => _send('GET', path, query: query, token: token);

  Future<Object?> post(
    String path, {
    Map<String, String>? query,
    Object? body,
    String? token,
  }) => _send('POST', path, query: query, body: body, token: token);

  Future<Object?> put(
    String path, {
    Map<String, String>? query,
    Object? body,
    String? token,
  }) => _send('PUT', path, query: query, body: body, token: token);

  Future<Object?> delete(
    String path, {
    Map<String, String>? query,
    Object? body,
    String? token,
  }) => _send('DELETE', path, query: query, body: body, token: token);

  /// 分类图标是相对路径（如 `../../public/img/...`），统一去掉相对前缀后
  /// 拼到静态资源域名；已是完整地址则原样返回。
  String resolveUrl(String raw) {
    final String text = raw.trim();
    if (text.isEmpty) return '';
    if (text.startsWith('http://') || text.startsWith('https://')) return text;
    final String path = text
        .replaceFirst(RegExp(r'^(\.\./)+'), '')
        .replaceFirst(RegExp(r'^/+'), '');
    final Uri? base = _parseHttpBase(assetBaseUrl);
    return base?.resolve(path).toString() ?? '';
  }

  void close() => _client.close();

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    String? token,
  }) async {
    final Uri uri = _buildUri(path, query);
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
    };
    final String? normalizedToken = token?.trim();
    if (normalizedToken != null && normalizedToken.isNotEmpty) {
      headers['UserToken'] = normalizedToken;
    }
    String? payload;
    if (body != null) {
      payload = jsonEncode(body);
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }

    final Future<http.Response> pending = switch (method) {
      'GET' => _client.get(uri, headers: headers),
      'POST' => _client.post(uri, headers: headers, body: payload),
      'PUT' => _client.put(uri, headers: headers, body: payload),
      'DELETE' => _client.delete(uri, headers: headers, body: payload),
      _ => throw ArgumentError.value(method, 'method'),
    };

    http.Response response;
    try {
      response = await pending.timeout(requestTimeout);
    } on TimeoutException {
      throw const LedgerTimeoutException();
    } on http.ClientException {
      throw const LedgerNetworkException();
    }

    final int status = response.statusCode;
    final String text = utf8.decode(response.bodyBytes, allowMalformed: true);
    _log(method, status);

    if (status == 401) {
      throw const LedgerUnauthorizedException();
    }
    if (status == 404) {
      throw const LedgerNotFoundException();
    }
    if (status < 200 || status >= 300) {
      throw LedgerApiException(
        status,
        _extractMessage(text) ?? '服务异常（$status），请稍后重试',
      );
    }
    if (text.trim().isEmpty) return null;

    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      // 写接口可能返回纯文本，读接口返回非 JSON 则视为解析失败。
      if (method == 'GET') throw const LedgerParseException();
      return null;
    }
    return _unwrap(decoded);
  }

  static Uri? _parseHttpBase(String value) {
    final Uri? uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    return uri;
  }

  Uri _buildUri(String path, Map<String, String>? query) {
    final String normalized = path.startsWith('/') ? path.substring(1) : path;
    final Uri? base = _parseHttpBase(baseUrl);
    if (base == null) {
      throw const LedgerNetworkException(
        '请在 config.local.json 中设置有效的 LEDGER_BASE_URL，并使用 --dart-define-from-file 重新构建',
      );
    }
    final Uri uri = base.resolve(normalized);
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: <String, String>{...uri.queryParameters, ...query},
    );
  }

  /// 有信封时取 `Data`，并校验业务码；无信封原样返回。
  Object? _unwrap(Object? decoded) {
    final Map<String, dynamic>? map = _asMap(decoded);
    if (map == null) return decoded;

    final Object? rawCode = map['Code'] ?? map['code'];
    if (rawCode == null) return decoded;

    final int code = int.tryParse('$rawCode') ?? -1;
    if (code != 200 && code != 0) {
      final String message = '${map['Message'] ?? map['message'] ?? '请求失败'}';
      throw LedgerApiException(code, message.trim().isEmpty ? '请求失败' : message);
    }
    return map.containsKey('Data') ? map['Data'] : decoded;
  }

  String? _extractMessage(String text) {
    if (text.trim().isEmpty) return null;
    try {
      final Map<String, dynamic>? map = _asMap(jsonDecode(text));
      if (map == null) return null;
      final Object? message = map['Message'] ?? map['message'] ?? map['msg'];
      final String value = message == null ? '' : '$message'.trim();
      return value.isEmpty ? null : value;
    } on FormatException {
      return null;
    }
  }

  Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map(
        (Object? key, Object? item) => MapEntry<String, dynamic>('$key', item),
      );
    }
    return null;
  }

  void _log(String method, int status) {
    if (!kDebugMode) return;
    debugPrint('[ledger] $method -> $status');
  }
}
