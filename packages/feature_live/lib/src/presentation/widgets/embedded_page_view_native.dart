import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../utils/stream_url_utils.dart';

/// 原生端网页兜底：用 WebView 内嵌展示来源播放页。
///
/// 仅在全部直连线路失效/异常时由播放页使用；顶部保留 App 自己的返回按钮，
/// 第三方页面无法接管导航，用户随时可以返回。
class EmbeddedPageView extends StatefulWidget {
  const EmbeddedPageView({super.key, required this.url, this.userAgent});

  final String url;

  /// 部分站点对移动 UA 会跳转到不可达的移动站，需按线路指定的 UA 打开。
  final String? userAgent;

  @override
  State<EmbeddedPageView> createState() => _EmbeddedPageViewState();
}

class _EmbeddedPageViewState extends State<EmbeddedPageView> {
  late final WebViewController _controller;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final String userAgent = widget.userAgent?.trim() ?? '';
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted && !_loaded) setState(() => _loaded = true);
          },
          onWebResourceError: (WebResourceError error) {
            // 主文档失败时收起加载态，避免一直转圈；页面内容由 WebView 自行展示。
            if ((error.isForMainFrame ?? false) && mounted && !_loaded) {
              setState(() => _loaded = true);
            }
          },
          // 只允许 http/https，拦截自定义 scheme 与外部 App 唤起。
          onNavigationRequest: (NavigationRequest request) {
            final Uri? uri = Uri.tryParse(request.url);
            if (uri == null ||
                (uri.scheme != 'http' && uri.scheme != 'https')) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    unawaited(_load(userAgent));
  }

  Future<void> _load(String userAgent) async {
    // 未指定专用 UA 时使用完整 Safari UA，避免第三方站点识别为 WebView 后返回空白页。
    final String effective = userAgent.isNotEmpty ? userAgent : kLiveUserAgent;
    try {
      await _controller.setUserAgent(effective);
    } on Object {
      // 设置 UA 失败时仍尝试加载。
    }
    if (!mounted) return;
    try {
      await _controller.loadRequest(Uri.parse(widget.url));
    } on Object {
      if (mounted && !_loaded) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        WebViewWidget(controller: _controller),
        if (!_loaded)
          const ColoredBox(
            color: Color(0xFF000000),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}
