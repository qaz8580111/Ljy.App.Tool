import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/live_source_option.dart';
import '../../domain/repositories/live_source_options_repository.dart';
import '../../utils/live_error.dart';

/// 后台系统字典接口：`GET api/SysDic/GetOptions?category=LIVE&key=SOURCE_URL`。
///
/// 只处理传输、超时与 `{Code, Message, Data}` 解包；匿名 GET，不注入 `UserToken`。
class SysDicLiveSourceRepository implements LiveSourceOptionsRepository {
  SysDicLiveSourceRepository({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _baseUrl = _normalizeBaseUrl(
         baseUrl ?? const String.fromEnvironment('LIVE_BASE_URL'),
       );

  static const String _optionsPath = 'api/SysDic/GetOptions';
  static const String _category = 'LIVE';
  static const String _key = 'SOURCE_URL';

  final http.Client _client;
  final bool _ownsClient;
  final String _baseUrl;
  final Duration timeout;

  void close() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<List<LiveSourceOption>> loadOptions() async {
    final Uri uri = _buildUri();
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const <String, String>{'Accept': 'application/json'})
          .timeout(timeout);
    } on TimeoutException {
      throw const LiveException('直播源配置请求超时，请检查网络后重试');
    } on Object {
      throw const LiveException('直播源配置加载失败，请检查网络后重试');
    }
    return _parse(response);
  }

  Uri _buildUri() {
    final Uri? base = Uri.tryParse(_baseUrl);
    if (_baseUrl.isEmpty ||
        base == null ||
        base.host.isEmpty ||
        (base.scheme != 'http' && base.scheme != 'https')) {
      throw const LiveException(
        '请在 config.local.json 中设置有效的 LIVE_BASE_URL，并使用 --dart-define-from-file 重新构建',
      );
    }
    final Uri path = Uri.parse('$_baseUrl/$_optionsPath');
    return path.replace(
      queryParameters: const <String, String>{
        'category': _category,
        'key': _key,
      },
    );
  }

  List<LiveSourceOption> _parse(http.Response response) {
    final Map<String, dynamic>? payload = _decodeBody(response);
    if (payload == null) {
      if (response.statusCode == 404) {
        throw const LiveException('直播源配置接口不存在（404），请确认后台版本');
      }
      throw LiveException('直播源配置请求失败（${response.statusCode}）');
    }
    final int code = _asInt(payload['Code'], fallback: response.statusCode);
    final String message = payload['Message']?.toString().trim() ?? '';
    if (code != 200) {
      throw LiveException(
        message.isEmpty ? '直播源配置加载失败（$code）' : '直播源配置加载失败：$message',
      );
    }
    final Object? data = payload['Data'];
    if (data is! List) return const <LiveSourceOption>[];
    final List<LiveSourceOption> result = <LiveSourceOption>[];
    final Set<String> seen = <String>{};
    for (final Object? item in data) {
      if (item is! Map) continue;
      final String value = _readField(item, 'Value').trim();
      final Uri? uri = Uri.tryParse(value);
      if (uri == null ||
          uri.host.isEmpty ||
          (uri.scheme != 'http' && uri.scheme != 'https')) {
        continue;
      }
      if (!seen.add(value)) continue;
      final String label = _readField(item, 'Label').trim();
      result.add(
        LiveSourceOption(label: label.isEmpty ? uri.host : label, url: value),
      );
    }
    return result;
  }

  static Map<String, dynamic>? _decodeBody(http.Response response) {
    try {
      final Object? decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on Object {
      // 非 JSON 响应交给状态码分支处理。
    }
    return null;
  }

  static String _readField(Map<dynamic, dynamic> json, String name) {
    final Object? value = json[name] ?? json[name[0].toLowerCase() + name.substring(1)];
    return value?.toString() ?? '';
  }

  static int _asInt(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static String _normalizeBaseUrl(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return value;
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }
}
