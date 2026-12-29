import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../data/sniffer/webview_stream_sniffer.dart';

/// 把嗅探会话的 WebView 挂进组件树；页面通过布局控制其可见性。
class SnifferWebView extends StatelessWidget {
  const SnifferWebView({super.key, required this.session});

  final WebViewSniffSession session;

  @override
  Widget build(BuildContext context) {
    if (!session.isSupported) return const SizedBox.shrink();
    return WebViewWidget(controller: session.controller);
  }
}
