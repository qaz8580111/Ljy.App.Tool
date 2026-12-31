import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../domain/entities/live_stream.dart';
import '../../../utils/stream_url_utils.dart';
import 'flv_hls_remuxer.dart';

/// 本机 FLV→HLS 中继：拉取 FLV 直播流，实时重封装为 HLS 并提供给本机 AVPlayer。
///
/// 仅在原生端（dart:io）使用；只为 127.0.0.1 临时端口服务，播完即释放。
class FlvHlsRelay {
  FlvHlsRelay._(this._server, this._client, this._remuxer);

  /// AVPlayer 起播至少需要多个分片，初始只有 1 个分片时容易一直缓冲。
  static const int _minReadySegments = 2;

  final HttpServer _server;
  final HttpClient _client;
  final FlvHlsRemuxer _remuxer;
  final StreamController<String> _errors = StreamController<String>.broadcast();
  StreamSubscription<List<int>>? _subscription;
  bool _stopped = false;
  bool _errorReported = false;

  /// 播放列表地址：`http://127.0.0.1:<port>/index.m3u8`。
  String get playlistUrl => 'http://127.0.0.1:${_server.port}/index.m3u8';

  /// 起播后拉流中断/解码失败等错误，供播放内核及时切源或回退网页兜底。
  Stream<String> get errors => _errors.stream;

  /// 启动中继并等待首个分片就绪；超时或编码不支持时抛出异常。
  static Future<FlvHlsRelay> start(
    LiveStream stream, {
    Duration timeout = const Duration(seconds: 14),
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = kLiveUserAgent;
    final FlvHlsRemuxer remuxer = FlvHlsRemuxer();
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final FlvHlsRelay relay = FlvHlsRelay._(server, client, remuxer);
    unawaited(relay._serve());
    unawaited(relay._pull(stream));
    try {
      await relay._waitReady(timeout);
      return relay;
    } on Object {
      await relay.stop();
      rethrow;
    }
  }

  Future<void> _waitReady(Duration timeout) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (!_stopped) {
      final String? failure = _remuxer.error;
      if (failure != null) throw StateError(failure);
      if (_remuxer.segments.length >= _minReadySegments) return;
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('FLV 流加载超时');
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    throw StateError('播放已取消');
  }

  Future<void> _pull(LiveStream stream) async {
    try {
      final HttpClientRequest request = await _client.getUrl(
        Uri.parse(stream.url),
      );
      final Map<String, String> headers = <String, String>{
        'User-Agent': kLiveUserAgent,
        'Accept': '*/*',
        ...stream.headers,
        if (stream.referer.isNotEmpty) 'Referer': stream.referer,
      };
      headers.forEach(request.headers.set);
      final HttpClientResponse response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 400) {
        _fail('FLV 线路请求失败（${response.statusCode}）');
        return;
      }
      _subscription = response.listen(
        (List<int> chunk) {
          if (_stopped) return;
          _remuxer.addBytes(chunk);
          if (_remuxer.error != null) {
            _fail(_remuxer.error!);
          }
        },
        onError: (Object _) => _fail('FLV 直播流连接中断'),
        onDone: () {
          _remuxer.flush();
          _fail(_remuxer.hasMedia ? 'FLV 直播流已结束' : 'FLV 直播流已结束，未获取到画面');
        },
        cancelOnError: true,
      );
    } on Object {
      _fail('FLV 线路无法连接');
    }
  }

  void _fail(String message) {
    if (_stopped || _errorReported) return;
    _errorReported = true;
    if (_remuxer.error == null) _remuxer.markFailed(message);
    if (!_errors.isClosed) _errors.add(_remuxer.error ?? message);
  }

  Future<void> _serve() async {
    try {
      await for (final HttpRequest request in _server) {
        unawaited(_handle(request));
      }
    } on Object {
      // 服务关闭时结束循环。
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final HttpResponse response = request.response;
    try {
      final String path = request.uri.path;
      if (path == '/index.m3u8') {
        final List<int> playlistBytes = utf8.encode(_remuxer.playlist());
        response.headers
          ..set('content-type', 'application/vnd.apple.mpegurl')
          ..set('cache-control', 'no-store')
          ..set('content-length', '${playlistBytes.length}');
        if (request.method != 'HEAD') response.add(playlistBytes);
        await response.close();
        return;
      }
      final RegExpMatch? match = RegExp(r'^/seg(\d+)\.ts$').firstMatch(path);
      if (match == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final int? sequence = int.tryParse(match.group(1)!);
      final HlsSegment? segment = sequence == null
          ? null
          : _remuxer.segmentBySequence(sequence);
      if (segment == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final Uint8List bytes = segment.bytes;
      response.headers
        ..set('content-type', 'video/mp2t')
        ..set('accept-ranges', 'bytes')
        ..set('cache-control', 'no-store');
      if (request.method == 'HEAD') {
        response.headers.set('content-length', '${bytes.length}');
        await response.close();
        return;
      }
      final String range = request.headers.value('range') ?? '';
      final List<int>? slice = _parseRange(range, bytes.length);
      if (slice != null) {
        final int start = slice[0];
        final int end = slice[1];
        response.statusCode = HttpStatus.partialContent;
        response.headers.set(
          'content-range',
          'bytes $start-$end/${bytes.length}',
        );
        response.headers.set('content-length', '${end - start + 1}');
        response.add(Uint8List.sublistView(bytes, start, end + 1));
      } else {
        response.headers.set('content-length', '${bytes.length}');
        response.add(bytes);
      }
      await response.close();
    } on Object {
      try {
        await response.close();
      } on Object {
        // 连接已断开。
      }
    }
  }

  /// 解析 `Range: bytes=start-end`；只支持单段范围。
  static List<int>? _parseRange(String header, int total) {
    if (total <= 0) return null;
    final RegExpMatch? match = RegExp(r'^bytes=(\d*)-(\d*)$')
        .firstMatch(header.trim());
    if (match == null) return null;
    final String rawStart = match.group(1)!;
    final String rawEnd = match.group(2)!;
    if (rawStart.isEmpty && rawEnd.isEmpty) return null;
    int start;
    int end;
    if (rawStart.isEmpty) {
      final int suffix = int.tryParse(rawEnd) ?? 0;
      if (suffix <= 0) return null;
      start = total - suffix;
      if (start < 0) start = 0;
      end = total - 1;
    } else {
      start = int.tryParse(rawStart) ?? 0;
      end = rawEnd.isEmpty ? total - 1 : int.tryParse(rawEnd) ?? total - 1;
      if (start < 0) start = 0;
      if (end >= total) end = total - 1;
    }
    if (start > end || start >= total) return null;
    return <int>[start, end];
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    try {
      await _subscription?.cancel();
    } on Object {
      // 忽略取消异常。
    }
    _subscription = null;
    _client.close(force: true);
    try {
      await _server.close(force: true);
    } on Object {
      // 忽略关闭异常。
    }
    if (!_errors.isClosed) await _errors.close();
  }
}
