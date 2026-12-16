import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;

import '../domain/sys_file.dart';
import 'files_download_stub.dart'
    if (dart.library.io) 'files_download_io.dart'
    if (dart.library.js_interop) 'files_download_web.dart';
import 'files_headers.dart';

export '../domain/sys_file.dart';

class FilesApiException implements Exception {
  const FilesApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final int? code;

  @override
  String toString() => message;
}

class FilesApi {
  FilesApi({
    http.Client? client,
    String? baseUrl,
    String? apiPrefix,
    String? Function()? token,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _baseUrl = baseUrl ?? const String.fromEnvironment('FILES_BASE_URL'),
       _apiPrefix =
           apiPrefix ?? const String.fromEnvironment('FILES_API_PREFIX'),
       _readToken = token ?? _noToken;

  static String? _noToken() => null;

  static const _timeout = Duration(seconds: 60);
  static const _maxFileSize = 30 * 1024 * 1024;
  static final _maxId = BigInt.parse('9223372036854775807');
  static final _idPattern = RegExp(r'^[1-9][0-9]{0,18}$');

  final http.Client _client;
  final bool _ownsClient;
  final String _baseUrl;
  final String _apiPrefix;
  final String? Function() _readToken;

  /// An injected client remains owned by the host.
  void close() {
    if (_ownsClient) _client.close();
  }

  Future<SysFilePage> list({required int pageIndex, int pageSize = 20}) async {
    if (pageIndex < 1 || pageSize < 1 || pageSize > 100) {
      throw const FilesApiException('页码必须大于 0，每页条数必须为 1–100。');
    }
    final data = await _jsonRequest('GET', 'List', {
      'pageIndex': '$pageIndex',
      'pageSize': '$pageSize',
    });
    if (data is! Map<String, dynamic>) _invalid();
    final rows = data['Rows'];
    final total = data['Total'];
    if (data['PageIndex'] is! int ||
        data['PageIndex'] != pageIndex ||
        data['PageSize'] is! int ||
        data['PageSize'] != pageSize ||
        total is! int ||
        total < 0 ||
        rows is! List ||
        rows.length > pageSize) {
      _invalid();
    }
    return SysFilePage(
      rows: rows.map(_fileItem).toList(),
      hasMore: total > 0 && pageIndex <= (total - 1) ~/ pageSize,
    );
  }

  Future<SysFileItem> detail(String id) async =>
      _fileItem(await _jsonRequest('GET', 'Detail', {'id': _checkedId(id)}));

  Future<void> delete(String id) async {
    await _jsonRequest('DELETE', 'Delete', {'id': _checkedId(id)});
  }

  Future<SysFileItem> upload(
    XFile file, {
    void Function(int, int?)? onProgress,
  }) async {
    final uri = _uri('Upload');
    final name = safeFileName(file.name);
    if (name == null) throw const FilesApiException('请选择文件名有效的文件。');
    final int length;
    try {
      length = await file.length();
    } on Exception {
      throw const FilesApiException('无法读取所选文件，请重新选择。');
    }
    if (length <= 0 || length > _maxFileSize) {
      throw const FilesApiException('上传文件不能为空，且不能超过 30 MiB。');
    }
    final abort = Completer<void>();
    final request = http.AbortableMultipartRequest(
      'POST',
      uri,
      abortTrigger: abort.future,
    );
    request.files.add(
      http.MultipartFile(
        'file',
        _tracked(file.openRead(), length, onProgress),
        length,
        filename: name,
      ),
    );
    return _fileItem(await _execute(request, abort, _jsonResponse));
  }

  Future<void> download(
    SysFileItem item, {
    void Function(int, int?)? onProgress,
    Rect? sharePositionOrigin,
  }) async {
    final id = _checkedId(item.id);
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      'GET',
      _uri('Download', {'id': id}),
      abortTrigger: abort.future,
    );
    await _execute(request, abort, (response) async {
      final type = mediaType(response.headers['content-type']);
      if (response.statusCode != 200) {
        throw _httpError(response.statusCode, await _readJson(response, type));
      }
      if (type != 'application/octet-stream') {
        throw const FilesApiException('服务器未返回有效的下载文件。');
      }
      final name =
          dispositionFileName(response.headers['content-disposition']) ??
          safeFileName(item.fileName) ??
          'file-$id';
      final encoding = response.headers['content-encoding']
          ?.trim()
          .toLowerCase();
      final length = encoding == null || encoding == 'identity'
          ? response.contentLength
          : null;
      try {
        await saveDownload(
          _tracked(response.stream.timeout(_timeout), length, onProgress),
          name,
          sharePositionOrigin,
        );
      } on TimeoutException {
        rethrow;
      } on http.ClientException {
        rethrow;
      } on FilesApiException {
        rethrow;
      } on UnsupportedError {
        throw const FilesApiException('当前平台不支持保存文件。');
      } on Exception {
        throw const FilesApiException('无法保存或分享文件，请重试。');
      }
    }, accept: 'application/octet-stream, application/json');
  }

  Future<Object?> _jsonRequest(
    String method,
    String action,
    Map<String, String> query,
  ) {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      _uri(action, query),
      abortTrigger: abort.future,
    );
    return _execute(request, abort, _jsonResponse);
  }

  Future<T> _execute<T>(
    http.BaseRequest request,
    Completer<void> abort,
    Future<T> Function(http.StreamedResponse) consume, {
    String accept = 'application/json',
  }) async {
    request.followRedirects = false;
    request.headers['Accept'] = accept;
    final token = _readToken()?.trim();
    if (token != null && token.isNotEmpty) request.headers['UserToken'] = token;
    try {
      return await consume(await _client.send(request).timeout(_timeout));
    } on TimeoutException {
      throw const FilesApiException('文件服务请求超时，请重试。');
    } on http.ClientException {
      throw const FilesApiException('无法连接文件服务，请检查网络后重试。');
    } catch (_) {
      // Stop an unconsumed response (e.g. a 200 HTML error page) as well.
      abort.complete();
      rethrow;
    } finally {
      if (!abort.isCompleted) abort.complete();
    }
  }

  Uri _uri(String action, [Map<String, String>? query]) {
    final base = Uri.tryParse(_baseUrl.trim());
    if (base == null ||
        base.host.isEmpty ||
        (base.scheme != 'http' && base.scheme != 'https') ||
        base.authority.contains('@') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const FilesApiException('请设置有效的 FILES_BASE_URL 文件服务地址。');
    }
    final segments = base.pathSegments.toList();
    while (segments.isNotEmpty && segments.last.isEmpty) {
      segments.removeLast();
    }
    final prefix = _apiPrefix.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    final prefixSegments = prefix.split('/');
    if (prefixSegments.any(
      (segment) =>
          segment.isEmpty ||
          segment == '.' ||
          segment == '..' ||
          RegExp(r'[\s:?#\\]').hasMatch(segment),
    )) {
      throw const FilesApiException('请设置有效的 FILES_API_PREFIX 文件接口前缀。');
    }
    return base.replace(
      pathSegments: [...segments, ...prefixSegments, action],
      queryParameters: query,
    );
  }

  static Future<Object?> _jsonResponse(http.StreamedResponse response) async {
    final type = mediaType(response.headers['content-type']);
    final json = await _readJson(response, type);
    if (response.statusCode != 200) throw _httpError(response.statusCode, json);
    if (type != 'application/json' ||
        json == null ||
        json['Code'] is! int ||
        json['Message'] is! String) {
      _invalid();
    }
    final code = json['Code'] as int;
    if (code != 200) {
      throw FilesApiException(
        _message(json['Message']) ?? '文件操作失败（$code）。',
        statusCode: 200,
        code: code,
      );
    }
    return json['Data'];
  }

  // Match complete JSON string tokens, rewriting only integer Id values before
  // jsonDecode can round a C# long to a JavaScript number.
  static final _jsonStrings = RegExp(
    r'"Id"(\s*:\s*)([0-9]+)(?=\s*[,}])|"(?:[^"\\]|\\[\s\S])*"',
  );

  static Future<Map<String, dynamic>?> _readJson(
    http.StreamedResponse response,
    String? type,
  ) async {
    if (type != 'application/json' && type != 'application/problem+json') {
      return null;
    }
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(_timeout)) {
      if (bytes.length + chunk.length > 1024 * 1024) return null;
      bytes.addAll(chunk);
    }
    try {
      final decoded = jsonDecode(
        utf8
            .decode(bytes)
            .replaceAllMapped(
              _jsonStrings,
              (match) =>
                  match[2] == null ? match[0]! : '"Id"${match[1]}"${match[2]}"',
            ),
      );
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static FilesApiException _httpError(int status, Map<String, dynamic>? json) {
    final code = json?['Code'];
    // Do not surface server exception details or proxy-generated pages.
    final message = status < 500 && code is int && code == status
        ? _message(json?['Message'])
        : null;
    final fallback = switch (status) {
      401 || 403 => '没有权限执行此文件操作。',
      404 => '文件不存在或文件服务不可用。',
      413 => '文件超过服务端允许的大小。',
      _ => '文件服务请求失败（HTTP $status）。',
    };
    return FilesApiException(
      message ?? fallback,
      statusCode: status,
      code: code is int ? code : null,
    );
  }

  static String? _message(Object? value) {
    if (value is! String ||
        value.length > 200 ||
        RegExp(r'[<>\x00-\x1f]').hasMatch(value)) {
      return null;
    }
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static SysFileItem _fileItem(Object? value) {
    if (value is! Map<String, dynamic>) _invalid();
    final id = value['Id'];
    final name = value['FileName'];
    final size = value['FileSize'];
    final time = value['CreateTime'];
    if (id is! String ||
        !_validId(id) ||
        name is! String ||
        name.trim().isEmpty ||
        size is! int ||
        size < 0 ||
        time is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$').hasMatch(time)) {
      _invalid();
    }
    return SysFileItem(
      id: id,
      fileName: name,
      fileSize: size,
      createTime: time,
    );
  }

  static bool _validId(String id) =>
      _idPattern.hasMatch(id) && BigInt.parse(id) <= _maxId;

  static String _checkedId(String id) {
    if (!_validId(id)) throw const FilesApiException('文件 ID 无效。');
    return id;
  }

  static Never _invalid() => throw const FilesApiException('文件服务返回的数据格式不正确。');

  static Stream<List<int>> _tracked(
    Stream<List<int>> stream,
    int? total,
    void Function(int, int?)? onProgress,
  ) async* {
    var count = 0;
    onProgress?.call(0, total);
    await for (final chunk in stream) {
      count += chunk.length;
      if (total != null && count > total) {
        throw const FilesApiException('文件大小与预期不符，传输已中止。');
      }
      yield chunk;
      onProgress?.call(count, total);
    }
    if (total != null && count != total) {
      throw const FilesApiException('文件传输不完整，请重试。');
    }
  }
}
