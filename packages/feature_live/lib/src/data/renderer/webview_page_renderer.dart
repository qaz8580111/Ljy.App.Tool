import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:webview_flutter/webview_flutter.dart';

import '../../domain/services/page_renderer.dart';
import '../../utils/stream_url_utils.dart';

/// 原生端（iOS / Android）的隐藏 WebView 页面渲染器。
///
/// 不挂载到界面：`WebViewController` 内部持有 WKWebView / WebView 实例，
/// 直接加载并执行 JS 读取 `document.documentElement.outerHTML` 即可。
class WebViewPageRenderer implements PageRenderer {
  const WebViewPageRenderer();

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  Future<String?> renderHtml(
    Uri uri, {
    Duration timeout = const Duration(seconds: 15),
    String? userAgent,
  }) async {
    if (!isSupported) return null;
    final Completer<void> loaded = Completer<void>();
    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (!loaded.isCompleted) loaded.complete();
          },
          onWebResourceError: (WebResourceError error) {
            if ((error.isForMainFrame ?? false) && !loaded.isCompleted) {
              loaded.completeError(error);
            }
          },
        ),
      );
    try {
      await controller.setUserAgent(userAgent ?? kLiveUserAgent);
      await controller.loadRequest(uri);
      await loaded.future.timeout(timeout);
      // 等待前端脚本请求接口并完成渲染；多次采样取内容更完整的一份，兼容 SPA 渐进渲染。
      String best = '';
      for (int i = 0; i < 3; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        final String html = await _readHtml(controller);
        if (html.length > best.length) best = html;
      }
      return best.isEmpty ? null : best;
    } on Object {
      return null;
    }
  }

  Future<String> _readHtml(WebViewController controller) async {
    final Object raw = await controller.runJavaScriptReturningResult(
      'document.documentElement ? document.documentElement.outerHTML : ""',
    );
    final String text = raw.toString();
    // Android 端返回的是 JSON 编码后的字符串，iOS 端直接返回字符串。
    if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
      try {
        final Object? decoded = jsonDecode(text);
        if (decoded is String) return decoded;
      } on Object {
        // 不是 JSON 字符串时按原文处理。
      }
    }
    return text;
  }
}
