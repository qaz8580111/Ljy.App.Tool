import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'soft_exam_exceptions.dart';
import 'soft_exam_json.dart';

/// 软考接口 HTTP 客户端：只处理传输、超时与统一 `{Code, Message, Data}` 解包。
class SoftExamApiClient {
  SoftExamApiClient({String? baseUrl, http.Client? httpClient})
    : baseUrl = _normalizeBaseUrl(baseUrl),
      _http = httpClient ?? http.Client();

  static const String defaultBaseUrl = String.fromEnvironment(
    'SOFT_EXAM_BASE_URL',
  );

  static const Duration _timeout = Duration(seconds: 20);

  final String baseUrl;
  final http.Client _http;

  Future<Object?> get(
    String path, {
    Map<String, String>? query,
  }) {
    final Uri uri = _uri(path, query: query);
    return _send(() => _http.get(uri, headers: const <String, String>{
      'Accept': 'application/json',
    }));
  }

  Future<Object?> post(
    String path, {
    Map<String, String>? query,
    Map<String, Object?> body = const <String, Object?>{},
  }) {
    final Uri uri = _uri(path, query: query);
    return _send(
      () => _http.post(
        uri,
        headers: const <String, String>{
          'Accept': 'application/json',
          'Content-Type': 'application/json; charset=utf-8',
        },
        body: jsonEncode(body),
      ),
    );
  }

  void close() => _http.close();

  Future<Object?> _send(Future<http.Response> Function() request) async {
    try {
      final http.Response response = await request().timeout(_timeout);
      return _unwrap(response);
    } on TimeoutException {
      throw const SoftExamTimeoutException();
    } on SoftExamException {
      rethrow;
    } on Object {
      throw const SoftExamNetworkException();
    }
  }

  Object? _unwrap(http.Response response) {
    if (response.statusCode == 401) {
      throw const SoftExamUnauthorizedException();
    }

    Map<String, dynamic>? payload;
    try {
      payload = seAsMap(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
    } on Object {
      payload = null;
    }

    if (payload == null) {
      if (response.statusCode == 404) {
        throw const SoftExamNotFoundException();
      }
      if (response.statusCode >= 400) {
        throw SoftExamApiException(
          response.statusCode,
          '服务异常（${response.statusCode}）',
        );
      }
      throw const SoftExamParseException();
    }

    final int code = seAsInt(payload['Code'], fallback: response.statusCode);
    final String message = seAsString(payload['Message']).trim();
    if (code == 200) return payload['Data'];

    switch (code) {
      case 401:
        throw const SoftExamUnauthorizedException();
      case 404:
        throw SoftExamApiException(
          404,
          message.isEmpty ? '请求的内容不存在' : message,
        );
      default:
        throw SoftExamApiException(
          code,
          message.isEmpty ? '请求失败（$code）' : message,
        );
    }
  }

  Uri _uri(String path, {Map<String, String>? query}) {
    final Uri? base = Uri.tryParse(baseUrl);
    if (base == null || base.host.isEmpty ||
        (base.scheme != 'https' && base.scheme != 'http')) {
      throw const SoftExamApiException(0, '请配置 SOFT_EXAM_BASE_URL');
    }
    final String cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final Uri uri = Uri.parse('$baseUrl/$cleanPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  static String _normalizeBaseUrl(String? raw) {
    final String value = (raw ?? defaultBaseUrl).trim();
    if (value.isEmpty) return defaultBaseUrl;
    return value.endsWith('/')
        ? value.substring(0, value.length - 1)
        : value;
  }
}
