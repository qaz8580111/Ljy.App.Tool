import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 原生端网页兜底：用 WebView 内嵌展示来源播放页。
///
/// 仅在全部直连线路失效/异常时由播放页使用；顶部保留 App 自己的返回按钮，
/// 第三方页面无法接管导航，用户随时可以返回。
class EmbeddedPageView extends StatefulWidget {
  const EmbeddedPageView({
    super.key,
    required this.url,
    this.userAgent,
  });

  final String url;

  /// 部分站点对移动 UA 会跳转到不可达的移动站，需按线路指定的 UA 打开。
  final String? userAgent;

  @override
  State<EmbeddedPageView> createState() => _EmbeddedPageViewState();
}

class _EmbeddedPageViewState extends State<EmbeddedPageView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final String userAgent = widget.userAgent?.trim() ?? '';
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000));
    if (userAgent.isNotEmpty) {
      _controller.setUserAgent(userAgent);
    }
    _controller
      ..setNavigationDelegate(
        NavigationDelegate(
          // 只允许 http/https，拦截自定义 scheme 与外部 App 唤起。
          onNavigationRequest: (NavigationRequest request) {
            final Uri? uri = Uri.tryParse(request.url);
            if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
