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
  Timer? _pollTimer;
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
    unawaited(_prepareAndLoad(controller, pageUri.toString()));
    _pollTimer ??= Timer.periodic(
      const Duration(milliseconds: 1200),
      (_) => unawaited(_poll()),
    );
    return controller;
  }

  Future<void> _prepareAndLoad(WebViewController controller, String url) async {
    try {
      await controller.setUserAgent(userAgent ?? kLiveUserAgent);
    } on Object {
      // 设置 UA 失败时仍尝试加载，避免直接放弃嗅探。
    }
    await _load(controller, url);
  }

  Future<void> _load(WebViewController controller, String url) async {
    try {
      await controller.loadRequest(Uri.parse(url));
    } on Object catch (error) {
      _lastError = error.toString();
    }
  }

  /// 原生侧主动轮询 DOM 与资源记录：iOS 离屏 WKWebView 会节流页面定时器，
  /// 注入脚本的 setInterval 可能不再触发，这里保证 SPA 后渲染出的 iframe 仍能被捕获。
  Future<void> _poll() async {
    final WebViewController? controller = _controller;
    if (_disposed || controller == null) return;
    final Object raw;
    try {
      raw = await controller.runJavaScriptReturningResult(kSnifferProbeScript);
    } on Object {
      return;
    }
    if (_disposed) return;
    String text = raw.toString();
    if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
      try {
        final Object? decoded = jsonDecode(text);
        if (decoded is String) text = decoded;
      } on Object {
        // 不是 JSON 字符串时按原文处理。
      }
    }
    if (text.isEmpty || text == '[]') return;
    try {
      final Object? decoded = jsonDecode(text);
      if (decoded is! List) return;
      for (final Object? item in decoded) {
        if (item is! Map) continue;
        _handleCaptured(
          item['type']?.toString() ?? '',
          unescapeUrlText(item['url']?.toString() ?? ''),
          pageUri.toString(),
        );
      }
    } on Object {
      // 忽略非法探测结果。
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
      _handleCaptured(
        decoded['type']?.toString() ?? '',
        unescapeUrlText(decoded['url']?.toString() ?? ''),
        decoded['page']?.toString() ?? pageUri.toString(),
      );
    } on Object {
      // 忽略非法消息。
    }
  }

  void _handleCaptured(String type, String url, String page) {
    if (_disposed || url.isEmpty) return;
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
    _pollTimer?.cancel();
    _pollTimer = null;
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
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!_done.isCompleted) {
      _done.complete(List<LiveStream>.unmodifiable(_streams.values));
    }
    await _captured.close();
  }
}
