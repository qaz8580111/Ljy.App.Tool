import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../../domain/entities/live_match.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/services/match_scraper.dart';
import '../../domain/services/page_renderer.dart';
import '../../utils/live_error.dart';
import '../../utils/stream_url_utils.dart';
import '../network/live_fetcher.dart';

/// 鲸鱼直播（jytv01.com）站点适配器。
///
/// 站点是 Nuxt SPA，列表页对 UA 做了重定向：
/// - 移动 UA 301 到 `m.jytv01.com`，该域名在部分网络下不可达；
/// - 桌面 UA 301 到 http 再 301 回 https，iOS 上直连与隐藏 WebView 都不稳定。
///
/// 真实数据来自同源 JSON 接口，GET 即可访问（Web 预览经本地代理同样兼容）：
/// - 列表：`/webapi/home/get_all?size=100&page=1`，返回 `data.list`；
///   每项含 `anchorid`、`title`、`pull_url`（直连 flv）、`category_title`、`start_time`。
/// 站点 CDN 同一路流同时提供 FLV 与 HLS：把 `pull_url` 的 `.flv` 换成 `.m3u8`
/// 即为标准 HLS 直播列表（3 秒分片、H.264 + AAC），iOS 上可由 AVPlayer 原生直连播放，
/// 无需本机 FLV 重封装，因此优先返回 HLS 线路；仅无法推导 HLS 时保留原始 FLV。
/// 接口不可用时回退隐藏 WebView 渲染列表页；线路始终附带详情页作为网页兜底（桌面 UA 打开）。
class JytvMatchScraper implements MatchScraper {
  JytvMatchScraper({
    this._clientFactory,
    LiveFetcher? fetcher,
    this._renderer,
    this.timeout = const Duration(seconds: 12),
  }) : _injectedFetcher = fetcher;

  final http.Client Function()? _clientFactory;
  final LiveFetcher? _injectedFetcher;
  final PageRenderer? _renderer;
  final Duration timeout;

  late final LiveFetcher _http =
      _injectedFetcher ??
      LiveFetcher(clientFactory: _clientFactory, timeout: timeout);

  static const String _origin = 'https://jytv01.com';
  static const String _apiPath = '/webapi/home/get_all';

  /// 接口只认桌面 UA（移动 UA 会被 301 到不可达的移动站）。
  static const Map<String, String> _jsonHeaders = <String, String>{
    'Accept': 'application/json, text/plain, */*',
    'User-Agent': kLiveDesktopUserAgent,
  };

  static const Map<String, String> _desktopHeaders = <String, String>{
    'User-Agent': kLiveDesktopUserAgent,
  };

  @override
  bool supports(Uri siteUri) {
    if (siteUri.scheme != 'http' && siteUri.scheme != 'https') return false;
    final String host = siteUri.host.toLowerCase();
    return host == 'jytv01.com' || host.endsWith('.jytv01.com');
  }

  @override
  Future<List<LiveMatch>> fetchMatches(Uri siteUri) async {
    if (!supports(siteUri)) return const <LiveMatch>[];
    final String? directId = _directLiveId(siteUri);
    if (directId != null) {
      return <LiveMatch>[
        LiveMatch(
          id: 'jytv:$directId',
          title: '直播 $directId',
          detailUrl: '$_origin/live?id=$directId',
          origin: siteUri.host,
        ),
      ];
    }
    LiveException? failure;
    try {
      final List<Map<Object?, Object?>> rooms = await _fetchRooms();
      final List<LiveMatch> matches = _matchesFromRooms(rooms, siteUri);
      if (matches.isNotEmpty) return matches;
    } on LiveException catch (error) {
      failure = error;
    }
    // 接口被拦截时回退隐藏 WebView（桌面 UA）渲染列表页，避免整页抓不到场次。
    final String? rendered = await _renderHtml(siteUri);
    if (rendered != null && rendered.isNotEmpty) {
      final List<LiveMatch> matches = _matchesFromHtml(rendered, siteUri);
      if (matches.isNotEmpty) return matches;
    }
    if (failure != null) throw failure;
    return const <LiveMatch>[];
  }

  @override
  Future<List<LiveStream>> fetchStreams(LiveMatch match) async {
    final Uri? detailUri = Uri.tryParse(match.detailUrl);
    if (detailUri == null || !supports(detailUri)) {
      return const <LiveStream>[];
    }
    final String anchorId = _anchorIdOf(detailUri, match.id);
    final List<LiveStream> result = <LiveStream>[];
    if (anchorId.isNotEmpty) {
      final Map<Object?, Object?>? room = await _findRoom(anchorId);
      if (room != null) {
        final String? url = resolveStreamUrl(
          room['pull_url']?.toString() ?? '',
          base: '$_origin/',
        );
        final LiveStreamKind kind = url == null
            ? LiveStreamKind.unknown
            : detectStreamKind(url);
        if (url != null && kind != LiveStreamKind.unknown) {
          final String title = room['title']?.toString().trim() ?? '';
          final String label = title.isEmpty ? '直播线路' : title;
          // 同一路流在站点 CDN 上同时提供 FLV 与 HLS：优先用 HLS 原生直连，
          // 推导不出 HLS 时才退回 FLV（需要本机重封装）。
          final String? hlsUrl = _hlsVariantOf(url);
          final String playUrl = hlsUrl ?? url;
          result.add(
            LiveStream(
              url: playUrl,
              kind: hlsUrl == null ? kind : LiveStreamKind.hls,
              label: label,
              quality: detectQuality(playUrl, context: title),
              referer: '$_origin/',
              origin: 'adapter',
              headers: _desktopHeaders,
            ),
          );
        }
      }
    }
    // 直连拿不到（或房间刚开播/已下播）时仍保留详情页网页兜底，桌面 UA 避免被跳去移动站。
    result.add(
      LiveStream(
        url: detailUri.toString(),
        kind: LiveStreamKind.page,
        label: '网页兜底',
        origin: 'page',
        headers: _desktopHeaders,
      ),
    );
    return result;
  }

  Future<List<Map<Object?, Object?>>> _fetchRooms() async {
    final Uri apiUri = Uri.parse('$_origin$_apiPath?size=100&page=1');
    final http.Response response = await _http.get(
      apiUri,
      headers: _jsonHeaders,
      referer: '$_origin/',
    );
    if (response.statusCode != 200) {
      throw LiveException('场次接口请求失败（${response.statusCode}）');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const LiveException('场次接口返回格式异常');
    }
    if (decoded is! Map) return const <Map<Object?, Object?>>[];
    final Object? data = decoded['data'];
    final Object? list = data is Map ? data['list'] : null;
    if (list is! List) return const <Map<Object?, Object?>>[];
    return list.whereType<Map<Object?, Object?>>().toList(growable: false);
  }

  static List<LiveMatch> _matchesFromRooms(
    List<Map<Object?, Object?>> rooms,
    Uri siteUri,
  ) {
    final List<LiveMatch> matches = <LiveMatch>[];
    final Set<String> seen = <String>{};
    for (final Map<Object?, Object?> room in rooms) {
      final String anchorId = room['anchorid']?.toString().trim() ?? '';
      if (anchorId.isEmpty || !seen.add(anchorId)) continue;
      final String title = room['title']?.toString().trim() ?? '';
      matches.add(
        LiveMatch(
          id: 'jytv:$anchorId',
          title: title.isEmpty ? '直播 $anchorId' : title,
          detailUrl: '$_origin/live?id=$anchorId',
          league: room['category_title']?.toString().trim() ?? '',
          startTimeText: extractTimeText(room['start_time']?.toString() ?? ''),
          origin: siteUri.host,
        ),
      );
    }
    return matches;
  }

  static List<LiveMatch> _matchesFromHtml(String html, Uri siteUri) {
    final dom.Document document = html_parser.parse(html);
    final List<LiveMatch> matches = <LiveMatch>[];
    final Set<String> seen = <String>{};
    for (final dom.Element anchor in document.querySelectorAll(
      'a.live-item[href]',
    )) {
      final String href = anchor.attributes['href']?.trim() ?? '';
      final String id = Uri.tryParse(href)?.queryParameters['id']?.trim() ?? '';
      if (id.isEmpty || !seen.add(id)) continue;
      final String title =
          anchor.querySelector('h6')?.text.trim() ?? anchor.text.trim();
      matches.add(
        LiveMatch(
          id: 'jytv:$id',
          title: title.isEmpty ? '直播 $id' : title,
          detailUrl: '$_origin/live?id=$id',
          origin: siteUri.host,
        ),
      );
    }
    return matches;
  }

  Future<String?> _renderHtml(Uri uri) async {
    final PageRenderer? renderer = _renderer;
    if (renderer == null || !renderer.isSupported) return null;
    try {
      return await renderer.renderHtml(
        uri,
        timeout: timeout + const Duration(seconds: 8),
        userAgent: kLiveDesktopUserAgent,
      );
    } on Object {
      return null;
    }
  }

  Future<Map<Object?, Object?>?> _findRoom(String anchorId) async {
    try {
      final List<Map<Object?, Object?>> rooms = await _fetchRooms();
      for (final Map<Object?, Object?> room in rooms) {
        if (room['anchorid']?.toString() == anchorId) return room;
      }
    } on Object {
      // 列表接口异常时仍返回详情页网页兜底。
    }
    return null;
  }

  /// 同一路流在站点 CDN 上同时提供 FLV 与 HLS：`xxx.flv` 对应 `xxx.m3u8`。
  static String? _hlsVariantOf(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return null;
    final String path = uri.path;
    if (!path.toLowerCase().endsWith('.flv')) return null;
    final String hlsPath = '${path.substring(0, path.length - 4)}.m3u8';
    return uri.replace(path: hlsPath).toString();
  }

  static String? _directLiveId(Uri siteUri) {
    final String path = siteUri.path;
    if (!path.endsWith('/live')) return null;
    final String id = siteUri.queryParameters['id']?.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  static String _anchorIdOf(Uri detailUri, String matchId) {
    final String fromQuery = detailUri.queryParameters['id']?.trim() ?? '';
    if (fromQuery.isNotEmpty) return fromQuery;
    return matchId.startsWith('jytv:') ? matchId.substring(5) : '';
  }
}
