import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/live_match.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/services/match_scraper.dart';
import '../../utils/live_error.dart';
import '../../utils/stream_url_utils.dart';
import '../network/live_fetcher.dart';

/// 021anlan 站点适配器。
///
/// 该站是 Vue SPA，列表页首屏只有空壳，静态 HTML 里没有任何场次；
/// 真实数据来自同源 JSON 接口：
/// - 列表：`/prod-api/match/list/new2?type=2`（1 足球 / 2 篮球），
///   返回 `topList`（直播中/热门）、`dataList`（未开赛）、`overList`（完场）；
/// - 详情：`/prod-api/match/detail?mid={id}&type={type}`，
///   返回 `data.matchinfo.live_urls`（线路名 + 直连 flv 地址）。
///
/// 走接口既避开 SPA 渲染问题，也能在 Web 预览（经本地代理）和 iPhone 原生端一致工作。
class AnlanMatchScraper implements MatchScraper {
  AnlanMatchScraper({
    this._clientFactory,
    LiveFetcher? fetcher,
    this.timeout = const Duration(seconds: 12),
  }) : _injectedFetcher = fetcher;

  final http.Client Function()? _clientFactory;
  final LiveFetcher? _injectedFetcher;
  final Duration timeout;

  late final LiveFetcher _http =
      _injectedFetcher ??
      LiveFetcher(clientFactory: _clientFactory, timeout: timeout);

  static const String _apiPrefix = '/prod-api';

  static const Map<String, String> _jsonHeaders = <String, String>{
    'Accept': 'application/json, text/plain, */*',
  };

  @override
  bool supports(Uri siteUri) {
    if (siteUri.scheme != 'http' && siteUri.scheme != 'https') return false;
    final String host = siteUri.host.toLowerCase();
    return host == '021anlan.com' || host.endsWith('.021anlan.com');
  }

  @override
  Future<List<LiveMatch>> fetchMatches(Uri siteUri) async {
    if (!supports(siteUri)) return const <LiveMatch>[];
    final String host = siteUri.host;
    final int type =
        int.tryParse(siteUri.queryParameters['type'] ?? '') ?? 2;
    final Uri apiUri = Uri.https(host, '$_apiPrefix/match/list/new2', <String, String>{
      'type': '$type',
    });
    final http.Response response = await _http.get(
      apiUri,
      headers: _jsonHeaders,
      referer: 'https://$host/',
    );
    if (response.statusCode != 200) {
      throw LiveException('场次接口请求失败（${response.statusCode}）');
    }
    final Object? decoded = jsonDecode(response.body);
    final Object? data = decoded is Map ? decoded['data'] : null;
    if (data is! Map) return const <LiveMatch>[];

    final List<LiveMatch> matches = <LiveMatch>[];
    final Set<String> seen = <String>{};
    for (final String bucket in const <String>[
      'topList',
      'dataList',
      'overList',
    ]) {
      final Object? rawList = data[bucket];
      if (rawList is! List) continue;
      for (final Object? raw in rawList) {
        if (raw is! Map) continue;
        final String id = raw['id']?.toString().trim() ?? '';
        if (id.isEmpty || !seen.add(id)) continue;
        final String home = raw['hteam_name']?.toString().trim() ?? '';
        final String away = raw['ateam_name']?.toString().trim() ?? '';
        final String title = (home.isNotEmpty && away.isNotEmpty)
            ? '$home VS $away'
            : (raw['name']?.toString().trim() ?? '比赛 $id');
        final String matchTime = raw['matchtime']?.toString().trim() ?? '';
        matches.add(
          LiveMatch(
            id: 'anlan:$id',
            title: title,
            detailUrl: Uri.https(host, '$_apiPrefix/match/detail', <String, String>{
              'mid': id,
              'type': '$type',
            }).toString(),
            league: raw['name']?.toString().trim() ?? '',
            startTimeText: extractTimeText(matchTime),
            statusText: _statusText(raw['status_up'], raw['status_up_name']),
            origin: host,
          ),
        );
      }
    }
    return matches;
  }

  @override
  Future<List<LiveStream>> fetchStreams(LiveMatch match) async {
    final Uri? detailUri = Uri.tryParse(match.detailUrl);
    if (detailUri == null || !supports(detailUri)) {
      return const <LiveStream>[];
    }
    final String host = detailUri.host;
    final String mid =
        detailUri.queryParameters['mid'] ?? detailUri.queryParameters['id'] ?? '';
    if (mid.isEmpty) return const <LiveStream>[];
    final int type =
        int.tryParse(detailUri.queryParameters['type'] ?? '') ?? 2;
    final Uri apiUri = Uri.https(host, '$_apiPrefix/match/detail', <String, String>{
      'mid': mid,
      'type': '$type',
    });
    final String referer = 'https://$host/';
    final http.Response response = await _http.get(
      apiUri,
      headers: _jsonHeaders,
      referer: referer,
    );
    if (response.statusCode != 200) {
      throw LiveException('线路接口请求失败（${response.statusCode}）');
    }
    final Object? decoded = jsonDecode(response.body);
    final Object? data = decoded is Map ? decoded['data'] : null;
    final Object? info = data is Map ? data['matchinfo'] : null;
    if (info is! Map) return const <LiveStream>[];

    final List<LiveStream> result = <LiveStream>[];
    final Set<String> seen = <String>{};
    for (final String key in const <String>[
      'live_urls',
      'global_live_urls',
      'mirror_live_urls',
    ]) {
      final Object? rawList = info[key];
      if (rawList is! List) continue;
      for (final Object? raw in rawList) {
        if (raw is! Map) continue;
        final String name = raw['name']?.toString().trim() ?? '';
        final List<(String, String)> candidates = <(String, String)>[
          (raw['url']?.toString() ?? '', name),
          (
            raw['standardStream']?.toString() ?? '',
            name.isEmpty ? '标清' : '$name·标清',
          ),
        ];
        for (final (String rawUrl, String label) in candidates) {
          final String? url = resolveStreamUrl(rawUrl, base: referer);
          if (url == null) continue;
          final LiveStreamKind kind = detectStreamKind(url);
          if (kind == LiveStreamKind.unknown) continue;
          if (!seen.add(dedupeKey(url))) continue;
          result.add(
            LiveStream(
              url: url,
              kind: kind,
              label: label,
              quality: detectQuality(url, context: label),
              referer: referer,
              origin: 'adapter',
            ),
          );
        }
      }
    }
    // 直连线路之外始终保留站点首页作为网页兜底：直连全部失效时由播放页切到内嵌网页。
    result.add(
      LiveStream(
        url: referer,
        kind: LiveStreamKind.page,
        label: '网页兜底',
        origin: 'page',
      ),
    );
    return result;
  }

  static String _statusText(Object? code, Object? name) {
    if (name is String) {
      final String text = name.trim();
      if (text.isNotEmpty && int.tryParse(text) == null) return text;
    }
    return switch (int.tryParse(code?.toString() ?? '')) {
      1 => '未开赛',
      2 => '进行中',
      8 || 10 => '完场',
      _ => '',
    };
  }
}
