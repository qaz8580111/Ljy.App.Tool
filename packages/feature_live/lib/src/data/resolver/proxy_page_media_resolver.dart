import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../domain/entities/live_stream.dart';
import '../../domain/services/page_media_resolver.dart';
import '../../utils/stream_url_utils.dart';
import '../network/live_fetcher.dart';

/// Web 预览用解析器：请求本地开发代理 `/resolve`，由无头浏览器打开播放页并捕获媒体地址。
///
/// 未运行代理或非 Web 平台时 [isSupported] 为 false，模块自动退回网页内嵌兜底。
class ProxyPageMediaResolver implements PageMediaResolver {
  ProxyPageMediaResolver({
    String? proxyBase,
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 32),
  }) : _base = proxyBase ?? LiveFetcher.kLiveProxyBase,
       _clientFactory = clientFactory ?? http.Client.new;

  final String _base;
  final http.Client Function() _clientFactory;
  final Duration timeout;

  @override
  bool get isSupported => kIsWeb && _base.isNotEmpty;

  @override
  Future<List<LiveStream>> resolve(LiveStream page) async {
    if (!isSupported || page.url.isEmpty) return const <LiveStream>[];
    final String base = _base.endsWith('/')
        ? _base.substring(0, _base.length - 1)
        : _base;
    final Uri uri = Uri.parse(
      '$base/resolve?url=${Uri.encodeQueryComponent(page.url)}',
    );
    final http.Client client = _clientFactory();
    try {
      final http.Response response = await client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return const <LiveStream>[];
      final Object? decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map) return const <LiveStream>[];
      final Object? urls = decoded['urls'];
      if (urls is! List) return const <LiveStream>[];
      final String prefix = page.label.trim().isEmpty ? '网页线路' : page.label.trim();
      final List<LiveStream> result = <LiveStream>[];
      int index = 1;
      for (final Object? raw in urls) {
        if (raw is! String) continue;
        final String? resolved = resolveStreamUrl(raw);
        if (resolved == null) continue;
        final LiveStreamKind kind = detectStreamKind(resolved);
        if (kind == LiveStreamKind.unknown) continue;
        result.add(
          LiveStream(
            url: resolved,
            kind: kind,
            label: '$prefix · 线路 $index',
            quality: detectQuality(resolved),
            referer: page.url,
            origin: 'resolver',
          ),
        );
        index++;
      }
      return result;
    } on Object {
      // 代理未启动或超时：保留网页线路兜底。
      return const <LiveStream>[];
    } finally {
      client.close();
    }
  }
}
