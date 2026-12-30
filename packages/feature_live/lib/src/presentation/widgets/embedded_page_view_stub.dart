import 'package:flutter/widgets.dart';

/// 非 Web / 非移动端的占位实现（测试环境等）。
class EmbeddedPageView extends StatelessWidget {
  const EmbeddedPageView({
    super.key,
    required this.url,
    this.userAgent,
  });

  final String url;
  final String? userAgent;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
