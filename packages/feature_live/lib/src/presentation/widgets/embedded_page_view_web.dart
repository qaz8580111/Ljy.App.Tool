import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Web 预览端网页兜底：用 iframe 内嵌展示来源播放页。
///
/// sandbox 不授予 allow-top-navigation / allow-popups，第三方页面无法把整个
/// 预览标签页跳走，返回键始终可用。
class EmbeddedPageView extends StatefulWidget {
  const EmbeddedPageView({
    super.key,
    required this.url,
    this.userAgent,
  });

  final String url;

  /// 浏览器 iframe 无法自定义 UA，保留字段以与原生端接口一致。
  final String? userAgent;

  @override
  State<EmbeddedPageView> createState() => _EmbeddedPageViewState();
}

class _EmbeddedPageViewState extends State<EmbeddedPageView> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType =
        'ljy-live-embed-${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final web.HTMLIFrameElement iframe =
          web.document.createElement('iframe') as web.HTMLIFrameElement
            ..src = widget.url
            ..style.border = 'none'
            ..style.width = '100%'
            ..style.height = '100%'
            ..setAttribute('allow', 'autoplay; fullscreen; encrypted-media')
            ..setAttribute(
              'sandbox',
              'allow-scripts allow-same-origin allow-presentation allow-forms',
            );
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
