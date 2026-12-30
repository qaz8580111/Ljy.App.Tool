import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../domain/entities/live_stream.dart';
import '../../domain/services/stream_sniffer.dart';
import '../../utils/stream_url_utils.dart';
import 'sniffer_scripts.dart';

/// 基于系统 WebView 的通用嗅探器。
///
/// 官方 webview_flutter 不支持文档开始注入脚本，这里在每次页面加载完成后
/// 注入 [kSnifferScript]，由脚本自身的 Hook 与定时扫描持续回传媒体地址。
class WebViewStreamSniffer implements StreamSniffer {
  const WebViewStreamSniffer();

  @override
  StreamSniffSession createSession(
    Uri pageUri, {
    Duration timeout = const Duration(seconds: 20),
    String? userAgent,
  }) {
    return WebViewSniffSession(
      pageUri: pageUri,
      timeout: timeout,
      userAgent: userAgent,
    );
  }
}

/// 一次嗅探会话：持有 WebViewController，页面通过 [SnifferWebView] 挂载视图。
class WebViewSniffSession implements StreamSniffSession {
  WebViewSniffSession({
    required this.pageUri,
    required this.timeout,
    this.userAgent,
  }) {
    _visited.add(pageUri.toString());
    if (!isSupported) {
      _done.complete(const <LiveStream>[]);
      return;
    }
    _hardTimer = Timer(timeout, _finish);
  }

  final Uri pageUri;
  final Duration timeout;
  final String? userAgent;

  final StreamController<LiveStream> _captured =
      StreamController<LiveStream>.broadcast();
  final Completer<List<LiveStream>> _done = Completer<List<LiveStream>>();
  final Map<String, LiveStream> _streams = <String, LiveStream>{};
  final Map<String, String> _iframes = <String, String>{};
  final List<String> _iframeQueue = <String>[];
  final Set<String> _visited = <String>{};

  WebViewController? _controller;
  Timer? _hardTimer;
  Timer? _settleTimer;
  bool _disposed = false;
  int _depth = 0;
  String? _lastError;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  Stream<LiveStream> get captured => _captured.stream;

  @override
  Future<List<LiveStream>> get done => _done.future;

  List<LiveStream> get currentStreams =>
      List<LiveStream>.unmodifiable(_streams.values);

  String? get lastError => _lastError;

  /// 页面通过 WebViewWidget 挂载时取用；非移动端不会访问。
  WebViewController get controller => _controller ??= _createController();

  WebViewController _createController() {
    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(userAgent ?? kLiveUserAgent)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel('LjyLiveSniff', onMessageReceived: _onMessage)
      ..setOnJavaScriptAlertDialog(
        (JavaScriptAlertDialogRequest request) async {},
      )
      ..setOnJavaScriptConfirmDialog(
        (JavaScriptConfirmDialogRequest request) async => false,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) => _inject(),
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? true) {
              _lastError = error.description;
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            final String url = request.url;
            if (url.startsWith('http://') || url.startsWith('https://')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    _load(controller, pageUri.toString());
    return controller;
  }

  Future<void> _load(WebViewController controller, String url) async {
    try {
      await controller.loadRequest(Uri.parse(url));
    } on Object catch (error) {
      _lastError = error.toString();
    }
  }

  Future<void> _inject() async {
    final WebViewController? controller = _controller;
    if (_disposed || controller == null) return;
    try {
      await controller.runJavaScript(kSnifferScript);
    } on Object {
      // 注入失败不致命，下一次页面完成会重试。
    }
  }

  void _onMessage(JavaScriptMessage message) {
    if (_disposed) return;
    try {
      final Object? decoded = jsonDecode(message.message);
      if (decoded is! Map) return;
      final String type = decoded['type']?.toString() ?? '';
      final String url = unescapeUrlText(decoded['url']?.toString() ?? '');
      final String page = decoded['page']?.toString() ?? pageUri.toString();
      if (url.isEmpty) return;
      if (type == 'iframe') {
        final String? embedded = extractEmbeddedMediaUrl(url);
        if (embedded != null) {
          _addMedia(embedded, referer: url);
          return;
        }
        if (_iframes.putIfAbsent(url, () => page) == page) {
          _iframeQueue.add(url);
        }
        return;
      }
      if (type != 'media') return;
      _addMedia(url, referer: page);
    } on Object {
      // 忽略非法消息。
    }
  }

  void _addMedia(String url, {required String referer}) {
    final LiveStreamKind kind = detectStreamKind(url);
    if (kind == LiveStreamKind.unknown) return;
    final String key = dedupeKey(url);
    if (_streams.containsKey(key)) return;
    final LiveStream stream = LiveStream(
      url: url,
      kind: kind,
      label: '嗅探线路 ${_streams.length + 1}',
      quality: detectQuality(url),
      referer: referer,
      origin: 'sniffer',
    );
    _streams[key] = stream;
    if (!_captured.isClosed) _captured.add(stream);
    _armSettleTimer();
  }

  /// 已抓到至少一条线路后，2.5 秒没有新线路就提前收敛，减少等待。
  void _armSettleTimer() {
    if (_done.isCompleted) return;
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 2500), _finish);
  }

  Future<void> _finish() async {
    if (_done.isCompleted || _disposed) return;
    // 没抓到直链但发现内嵌页：进入内嵌页再嗅探一层（最多 2 层）。
    if (_streams.isEmpty && _depth < 2 && _iframeQueue.isNotEmpty) {
      final String next = _iframeQueue.removeAt(0);
      if (_visited.add(next)) {
        _depth++;
        _hardTimer?.cancel();
        _hardTimer = Timer(timeout, _finish);
        final WebViewController? controller = _controller;
        if (controller != null) {
          await _load(controller, next);
          return;
        }
      }
    }
    _settleTimer?.cancel();
    _hardTimer?.cancel();
    _done.complete(List<LiveStream>.unmodifiable(_streams.values));
  }

  @override
  Future<void> stop() => _finish();

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _hardTimer?.cancel();
    _settleTimer?.cancel();
    if (!_done.isCompleted) {
      _done.complete(List<LiveStream>.unmodifiable(_streams.values));
    }
    await _captured.close();
  }
}
