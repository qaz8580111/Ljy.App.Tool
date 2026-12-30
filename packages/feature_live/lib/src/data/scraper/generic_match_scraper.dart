import 'dart:async';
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

/// 通用抓取器：不绑定任何具体站点，靠启发式规则解析场次与线路。
///
/// 列表页依次尝试：JSON-LD 结构化数据 → JRS 风格对阵卡片 → 带对阵描述的链接 → 锚文本启发式；
/// 详情页依次尝试：静态媒体地址 → JRS 线路容器二次解析 → 内嵌页再抓一层。
/// 仍解析不到的 JS 动态站，由 [StreamSniffer] 通过 WebView 兜底嗅探。
class GenericMatchScraper implements MatchScraper {
  GenericMatchScraper({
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

  static final RegExp _vsPattern = RegExp(
    r'\bvs\b|vs\.?|对|对阵',
    caseSensitive: false,
  );
  static final RegExp _vsStrictPattern = RegExp(
    r'\bvs\b|对阵',
    caseSensitive: false,
  );
  static final RegExp _clockPattern = RegExp(r'\d{1,2}\s*[:：]\s*\d{2}');
  static final RegExp _detailHrefPattern = RegExp(
    r'/(lanqiu|zuqiu|zhibo|live|match|video|basketball|football|nba|cba)/',
    caseSensitive: false,
  );
  static final RegExp _redirectUrlPattern = RegExp(
    r'''redirectUrl\s*=\s*['"]([^'"]+)['"]''',
  );
  static final RegExp _jsRedirectPattern = RegExp(
    r'''(?:(?:window\.)?location(?:\.href)?\s*=\s*|location\.(?:replace|assign)\(\s*)['"]([^'"]+)['"]''',
  );

  @override
  bool supports(Uri siteUri) =>
      siteUri.scheme == 'http' || siteUri.scheme == 'https';

  @override
  Future<List<LiveMatch>> fetchMatches(Uri siteUri) async {
    String? html;
    LiveException? failure;
    try {
      html = await _getText(siteUri);
    } on LiveException catch (error) {
      failure = error;
    }
    if (html != null) {
      final List<LiveMatch> matches = _matchesFromHtml(html, siteUri);
      if (matches.isNotEmpty) return matches;
    }
    // 直连被站点拦截（如 jytv01 移动端重置非浏览器连接）或列表由前端 JS 渲染时，
    // 原生端改用隐藏 WebView 渲染后再解析。
    final String? rendered = await _renderHtml(siteUri);
    if (rendered != null && rendered.isNotEmpty) {
      final List<LiveMatch> matches = _matchesFromHtml(rendered, siteUri);
      if (matches.isNotEmpty) return matches;
    }
    if (failure != null) throw failure;
    return const <LiveMatch>[];
  }

  List<LiveMatch> _matchesFromHtml(String html, Uri siteUri) {
    final List<LiveMatch> matches = parseMatches(html, siteUri);
    if (matches.isNotEmpty) return matches;
    // 直接粘贴某场次详情页：页面带媒体地址、内嵌页或 JRS 线路容器时，视为单场次。
    final bool hasStream = extractMediaUrls(
      html,
      base: siteUri.toString(),
    ).isNotEmpty;
    final bool hasIframe = extractIframes(html, siteUri).isNotEmpty;
    final bool hasJrsHolder =
        html.contains('id="zhibo_btn"') || html.contains("id='zhibo_btn'");
    final bool hasDetailMarkers =
        hasJrsHolder ||
        html.contains('livelivelive') ||
        html.contains('dplayer') ||
        (html.contains('ADVS') && html.contains('signal:'));
    if (hasStream || hasIframe || hasDetailMarkers) {
      return <LiveMatch>[
        LiveMatch(
          id: siteUri.toString(),
          title: parseTitle(html) ?? siteUri.host,
          detailUrl: siteUri.toString(),
          origin: siteUri.host,
        ),
      ];
    }
    return const <LiveMatch>[];
  }

  @override
  Future<List<LiveStream>> fetchStreams(LiveMatch match) async {
    final Uri? detailUri = Uri.tryParse(match.detailUrl);
    if (detailUri == null) return const <LiveStream>[];
    String? html;
    LiveException? failure;
    try {
      html = await _getText(detailUri);
    } on LiveException catch (error) {
      failure = error;
    }
    if (html != null) {
      final List<LiveStream> streams = await _streamsFromPage(html, detailUri);
      if (streams.isNotEmpty) return streams;
    }
    final String? rendered = await _renderHtml(detailUri);
    if (rendered != null && rendered.isNotEmpty) {
      final List<LiveStream> streams = await _streamsFromPage(
        rendered,
        detailUri,
      );
      if (streams.isNotEmpty) return streams;
    }
    if (failure != null) throw failure;
    return const <LiveStream>[];
  }

  Future<List<LiveStream>> _streamsFromPage(String html, Uri detailUri) async {
    final List<LiveStream> streams = _streamsFromHtml(
      html,
      detailUri,
      origin: 'adapter',
    );
    if (streams.isNotEmpty) return streams;
    final dom.Document document = html_parser.parse(html);
    // JRS 系站点：线路藏在 #zhibo_btn 的属性与 a[data-id] 里，需要二次请求解析出播放页。
    final List<LiveStream> jrs = await _parseJrsStreams(document, detailUri);
    if (jrs.isNotEmpty) return _expandJrsPages(jrs);
    // 详情页直接给出播放页链接（如 guangyuanfurnace：/play/123886_1.html）。
    final List<LiveStream> playPages = await _parsePlayPageLinks(
      document,
      detailUri,
    );
    if (playPages.isNotEmpty) return playPages;
    // 导航站 JS 中的 ADVS.signal 线路（如 8d6.net）：生成 /adv/signals.html 播放页。
    final List<LiveStream> advs = _parseAdvsSignals(html, detailUri);
    if (advs.isNotEmpty) return advs;
    // 静态内嵌页：逐层再抓一层，最多 3 个，单个失败不影响其余线路。
    final List<LiveStream> fromFrames = <LiveStream>[];
    for (final String frame in extractIframes(html, detailUri).take(3)) {
      final Uri? frameUri = Uri.tryParse(frame);
      if (frameUri == null) continue;
      try {
        final String frameHtml = await _getText(frameUri);
        fromFrames.addAll(
          _streamsFromHtml(frameHtml, frameUri, origin: 'adapter'),
        );
      } on Object {
        // 忽略单个内嵌页失败。
      }
    }
    return fromFrames;
  }

  Future<String?> _renderHtml(Uri uri) async {
    final PageRenderer? renderer = _renderer;
    if (renderer == null || !renderer.isSupported) return null;
    try {
      return await renderer.renderHtml(
        uri,
        timeout: timeout + const Duration(seconds: 8),
        userAgent: preferredUserAgentForHost(uri.host),
      );
    } on Object {
      return null;
    }
  }

  /// 从列表页 HTML 中提取场次：多策略叠加并按详情地址去重。
  static List<LiveMatch> parseMatches(String html, Uri siteUri) {
    final dom.Document document = html_parser.parse(html);
    final Set<String> seen = <String>{};
    final List<LiveMatch> matches = <LiveMatch>[];
    void add(LiveMatch match) {
      if (matches.length >= 120) return;
      if (seen.add(dedupeKey(match.detailUrl))) matches.add(match);
    }

    for (final LiveMatch match in _parseJsonLdMatches(document, siteUri)) {
      add(match);
    }
    for (final LiveMatch match in _parseMatchBlocks(document, siteUri)) {
      add(match);
    }
    for (final LiveMatch match in _parseTeamCardMatches(document, siteUri)) {
      add(match);
    }
    for (final LiveMatch match in _parseLiveItemCards(document, siteUri)) {
      add(match);
    }
    for (final LiveMatch match in _parseDescribedAnchors(document, siteUri)) {
      add(match);
    }
    for (final LiveMatch match in _parseAnchorTextMatches(document, siteUri)) {
      add(match);
    }
    return matches;
  }

  /// 策略一：JSON-LD 里的 SportsEvent / ItemList（结构化数据最准，如 8d6.net）。
  static List<LiveMatch> _parseJsonLdMatches(
    dom.Document document,
    Uri siteUri,
  ) {
    final List<LiveMatch> result = <LiveMatch>[];
    for (final dom.Element script in document.querySelectorAll(
      'script[type="application/ld+json"]',
    )) {
      final String raw = script.text.trim();
      if (raw.isEmpty) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on Object {
        continue;
      }
      final List<Map<Object?, Object?>> events = <Map<Object?, Object?>>[];
      _collectSportsEvents(decoded, events);
      for (final Map<Object?, Object?> event in events) {
        final String name = (event['name'] ?? '').toString().trim();
        final String url = (event['url'] ?? '').toString().trim();
        if (name.isEmpty || url.isEmpty) continue;
        final String? resolved = resolveStreamUrl(
          url,
          base: siteUri.toString(),
        );
        if (resolved == null) continue;
        final String start = (event['startDate'] ?? '').toString();
        result.add(
          LiveMatch(
            id: resolved,
            title: name,
            detailUrl: resolved,
            startTimeText: _timeFromIso(start) ?? extractTimeText(name),
            origin: siteUri.host,
          ),
        );
      }
    }
    return result;
  }

  static void _collectSportsEvents(
    Object? node,
    List<Map<Object?, Object?>> out,
  ) {
    if (node is List) {
      for (final Object? item in node) {
        _collectSportsEvents(item, out);
      }
      return;
    }
    if (node is! Map) return;
    final String type = (node['@type'] ?? '').toString();
    if (type.contains('SportsEvent')) {
      out.add(node);
      return;
    }
    final Object? list = node['itemListElement'];
    if (list is List) {
      for (final Object? entry in list) {
        if (entry is Map && entry['item'] != null) {
          _collectSportsEvents(entry['item'], out);
        } else {
          _collectSportsEvents(entry, out);
        }
      }
    }
    final Object? graph = node['@graph'];
    if (graph is List) _collectSportsEvents(graph, out);
  }

  static String? _timeFromIso(String raw) {
    final RegExpMatch? match = RegExp(
      r'\d{4}-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})',
    ).firstMatch(raw);
    if (match == null) return null;
    return '${match.group(1)}-${match.group(2)} '
        '${match.group(3)}:${match.group(4)}';
  }

  /// 策略二：JRS 风格对阵卡片（li.match-item / .match_list li）。
  static List<LiveMatch> _parseMatchBlocks(dom.Document document, Uri siteUri) {
    final List<LiveMatch> result = <LiveMatch>[];
    final Set<dom.Element> visited = <dom.Element>{};
    final List<dom.Element> blocks = <dom.Element>[
      ...document.querySelectorAll('li.match-item, .match-item'),
      ...document.querySelectorAll('.match_list li'),
    ];
    for (final dom.Element block in blocks) {
      if (!visited.add(block)) continue;
      final List<dom.Element> anchors = block
          .querySelectorAll('a[href]')
          .toList(growable: false);
      if (anchors.isEmpty) continue;
      dom.Element? link;
      for (final dom.Element anchor in anchors) {
        final String desc =
            '${anchor.attributes['alt'] ?? ''} '
            '${anchor.attributes['title'] ?? ''}';
        if (_vsStrictPattern.hasMatch(desc)) {
          link = anchor;
          break;
        }
      }
      if (link == null) {
        for (final dom.Element anchor in anchors) {
          final String href = anchor.attributes['href'] ?? '';
          if (_detailHrefPattern.hasMatch(href)) {
            link = anchor;
            break;
          }
        }
      }
      if (link == null) continue;
      final String? url = resolveStreamUrl(
        link.attributes['href'] ?? '',
        base: siteUri.toString(),
      );
      if (url == null) continue;
      final String home = _cleanText(block.querySelector('.home')?.text ?? '');
      final String away = _cleanText(block.querySelector('.away')?.text ?? '');
      String title = home.isNotEmpty && away.isNotEmpty ? '$home VS $away' : '';
      if (title.isEmpty) {
        final String desc = _cleanText(
          '${link.attributes['alt'] ?? ''} ${link.attributes['title'] ?? ''}',
        );
        title = _stripLiveSuffix(desc);
      }
      if (title.isEmpty) title = _cleanText(link.text);
      if (title.isEmpty) continue;
      final String time = _cleanText(block.querySelector('.time')?.text ?? '');
      final String league = _cleanText(
        block.querySelector('.league')?.text ?? '',
      );
      final String status = _cleanText(
        block.querySelector('.info_right')?.text ?? '',
      );
      result.add(
        LiveMatch(
          id: url,
          title: title,
          detailUrl: url,
          league: league,
          startTimeText: time.isNotEmpty ? time : extractTimeText(block.text),
          statusText: status,
          origin: siteUri.host,
        ),
      );
    }
    return result;
  }

  /// 策略二之二：主客队卡片（如 guangyuanfurnace 的 `.live-item1` / `.live-item-hot` / `.live-item`）。
  static List<LiveMatch> _parseTeamCardMatches(
    dom.Document document,
    Uri siteUri,
  ) {
    final List<LiveMatch> result = <LiveMatch>[];
    for (final dom.Element block in document.querySelectorAll(
      '.live-item1, .live-item-hot, .live-item',
    )) {
      final dom.Element? link = block.querySelector('a.live-see[href]');
      if (link == null) continue;
      final String? url = resolveStreamUrl(
        link.attributes['href'] ?? '',
        base: siteUri.toString(),
      );
      if (url == null) continue;
      final String home = _cleanText(
        block.querySelector('.live-team-h')?.text ?? '',
      );
      final String away = _cleanText(
        block.querySelector('.live-team-a')?.text ?? '',
      );
      if (home.isEmpty && away.isEmpty) continue;
      final String title = home.isNotEmpty && away.isNotEmpty
          ? '$home VS $away'
          : (home.isNotEmpty ? home : away);
      final String time = _cleanText(
        block.querySelector('.live-time-hot, .live-time')?.text ?? '',
      );
      final String league = _cleanText(
        block.querySelector('a.live-match')?.text ?? '',
      );
      final String status = _cleanText(
        block.querySelector('a.live-see')?.text ?? '',
      );
      result.add(
        LiveMatch(
          id: url,
          title: title,
          detailUrl: url,
          league: league,
          startTimeText: time.isNotEmpty ? time : extractTimeText(block.text),
          statusText: status,
          origin: siteUri.host,
        ),
      );
    }
    return result;
  }

  /// 策略二之三：整块链接卡片（如 jytv01 的 `a.live-item[href="/live?id=..."]`）。
  static List<LiveMatch> _parseLiveItemCards(
    dom.Document document,
    Uri siteUri,
  ) {
    final List<LiveMatch> result = <LiveMatch>[];
    for (final dom.Element anchor in document.querySelectorAll(
      'a.live-item[href]',
    )) {
      final String? url = resolveStreamUrl(
        anchor.attributes['href'] ?? '',
        base: siteUri.toString(),
      );
      if (url == null) continue;
      String title = _cleanText(
        anchor.querySelector('h6, .live-title, .title')?.text ?? '',
      );
      if (title.isEmpty) title = _cleanText(anchor.attributes['title'] ?? '');
      if (title.isEmpty) title = _cleanText(anchor.text);
      if (title.isEmpty) continue;
      if (title.length > 60) title = title.substring(0, 60);
      final String status = _cleanText(
        anchor.querySelector('.pop, .status, .live-status')?.text ?? '',
      );
      result.add(
        LiveMatch(
          id: url,
          title: _stripLiveSuffix(title),
          detailUrl: url,
          statusText: status,
          origin: siteUri.host,
        ),
      );
    }
    return result;
  }

  /// 详情页中的站内播放页链接（如 `/play/123886_1.html`）。
  ///
  /// 解析每个播放页：页面直接给出媒体地址时转为直连；若是跳转到第三方首页的壳页
  /// （如 guangyuanfurnace → crq1/qsq1 首页），标记为纯网页兜底（origin=page），
  /// 避免对没有播放器的首页做长时间 WebView 嗅探。
  Future<List<LiveStream>> _parsePlayPageLinks(
    dom.Document document,
    Uri detailUri,
  ) async {
    final RegExp playHref = RegExp(r'/play/[^/?#]+\.html(?:[?#]|$)');
    final Set<String> seen = <String>{};
    final List<LiveStream> raw = <LiveStream>[];
    for (final dom.Element anchor in document.querySelectorAll('a[href]')) {
      final String href = anchor.attributes['href']?.trim() ?? '';
      if (!playHref.hasMatch(href)) continue;
      final String? url = resolveStreamUrl(href, base: detailUri.toString());
      if (url == null || !seen.add(dedupeKey(url))) continue;
      final String label = _cleanText(anchor.text);
      raw.add(
        LiveStream(
          url: url,
          kind: LiveStreamKind.page,
          label: label.isEmpty ? '线路 ${raw.length + 1}' : label,
          referer: detailUri.toString(),
          origin: 'adapter',
        ),
      );
      if (raw.length >= 8) break;
    }
    if (raw.isEmpty) return raw;
    final List<LiveStream> resolved = await Future.wait(
      raw.map(_resolvePlayPage),
    );
    final Set<String> seenResolved = <String>{};
    final List<LiveStream> result = <LiveStream>[];
    for (final LiveStream line in resolved) {
      if (seenResolved.add(line.url)) result.add(line);
    }
    return result;
  }

  Future<LiveStream> _resolvePlayPage(LiveStream line) async {
    try {
      final Uri uri = Uri.parse(line.url);
      final String html = await _http.getText(
        uri,
        headers: _headersFor(uri),
        timeout: const Duration(seconds: 4),
      );
      final List<String> media = extractMediaUrls(html, base: line.url);
      if (media.isNotEmpty) {
        final String url = media.first;
        return LiveStream(
          url: url,
          kind: detectStreamKind(url),
          label: line.label,
          referer: line.url,
          origin: 'adapter',
        );
      }
      final String? target =
          _redirectUrlPattern.firstMatch(html)?.group(1) ??
          _jsRedirectPattern.firstMatch(html)?.group(1);
      if (target != null && target.trim().isNotEmpty) {
        final String? resolved = resolveStreamUrl(
          target.trim(),
          base: line.url,
        );
        if (resolved != null) {
          final Uri targetUri = Uri.parse(resolved);
          final bool genericHome =
              (targetUri.path.isEmpty || targetUri.path == '/') &&
              targetUri.query.isEmpty &&
              targetUri.fragment.isEmpty;
          return LiveStream(
            url: resolved,
            kind: line.kind,
            label: line.label,
            quality: line.quality,
            referer: line.url,
            origin: genericHome ? 'page' : 'adapter',
            headers: genericHome
                ? const <String, String>{}
                : _headersFor(targetUri),
          );
        }
      }
    } on Object {
      // 播放页解析失败时保留原始链接，交给后续嗅探或网页兜底。
    }
    return line;
  }

  /// 导航站详情页 JS 里的 `ADVS.signal` 线路数组（如 8d6.net）。
  static List<LiveStream> _parseAdvsSignals(String html, Uri detailUri) {
    final RegExpMatch? signalMatch = RegExp(r'signal\s*:\s*(\[[^\]]*\])')
        .firstMatch(html);
    if (signalMatch == null) return const <LiveStream>[];
    final String param =
        RegExp(r'''PARAM\s*=\s*["']([^"']+)["']''')
            .firstMatch(html)
            ?.group(1)
            ?.trim() ??
        '';
    final List<LiveStream> result = <LiveStream>[];
    final Iterable<RegExpMatch> entries = RegExp(
      r'''name\s*:\s*["']([^"']*)["']\s*,\s*trace\s*:\s*["']([^"']+)["']''',
    ).allMatches(signalMatch.group(1)!);
    int index = 0;
    for (final RegExpMatch entry in entries) {
      final String trace = entry.group(2)?.trim() ?? '';
      if (trace.isEmpty) continue;
      final String rawName = entry.group(1)?.trim() ?? '';
      final String label = rawName.isEmpty ? '线路 ${index + 1}' : rawName;
      final String path =
          '/adv/signals.html?trace=${Uri.encodeQueryComponent(trace)}'
          '&pos=signal$index'
          '${param.isEmpty ? '' : '&param=${Uri.encodeQueryComponent(param)}'}';
      final String? url = resolveStreamUrl(path, base: detailUri.toString());
      if (url != null) {
        result.add(
          LiveStream(
            url: url,
            kind: LiveStreamKind.page,
            label: label,
            referer: detailUri.toString(),
            origin: 'adapter',
          ),
        );
      }
      index++;
      if (result.length >= 8) break;
    }
    return result;
  }

  /// 策略三：带 title / alt 对阵描述的链接（多数 JRS 模板的通用写法）。
  static List<LiveMatch> _parseDescribedAnchors(
    dom.Document document,
    Uri siteUri,
  ) {
    final List<LiveMatch> result = <LiveMatch>[];
    for (final dom.Element anchor in document.querySelectorAll('a[href]')) {
      final String desc = _cleanText(
        '${anchor.attributes['title'] ?? ''} '
        '${anchor.attributes['alt'] ?? ''}',
      );
      if (desc.isEmpty || desc.length > 80) continue;
      if (!_vsStrictPattern.hasMatch(desc)) continue;
      final String href = anchor.attributes['href']?.trim() ?? '';
      if (href.isEmpty ||
          href.startsWith('#') ||
          href.toLowerCase().startsWith('javascript')) {
        continue;
      }
      final String? url = resolveStreamUrl(href, base: siteUri.toString());
      if (url == null) continue;
      final String title = _stripLiveSuffix(desc);
      result.add(
        LiveMatch(
          id: url,
          title: title.isEmpty ? desc : title,
          detailUrl: url,
          startTimeText: extractTimeText(desc),
          origin: siteUri.host,
        ),
      );
    }
    return result;
  }

  /// 策略四：锚文本启发式（文本里同时出现对阵与时间/联赛特征）。
  static List<LiveMatch> _parseAnchorTextMatches(
    dom.Document document,
    Uri siteUri,
  ) {
    final List<LiveMatch> result = <LiveMatch>[];
    for (final dom.Element anchor in document.querySelectorAll('a[href]')) {
      final String text = _cleanText(anchor.text);
      final String href = anchor.attributes['href']?.trim() ?? '';
      if (text.length < 2 || text.length > 80) continue;
      if (href.isEmpty ||
          href.startsWith('#') ||
          href.toLowerCase().startsWith('javascript')) {
        continue;
      }
      if (!looksLikeMatch(text)) continue;
      final String? url = resolveStreamUrl(href, base: siteUri.toString());
      if (url == null) continue;
      result.add(
        LiveMatch(
          id: url,
          title: text,
          detailUrl: url,
          startTimeText: extractTimeText(text),
          origin: siteUri.host,
        ),
      );
    }
    return result;
  }

  /// JRS 系详情页：`#zhibo_btn` 携带站点参数，`a[data-id]` 是各条线路。
  Future<List<LiveStream>> _parseJrsStreams(
    dom.Document document,
    Uri detailUri,
  ) async {
    final dom.Element? holder = document.querySelector('#zhibo_btn');
    if (holder == null) return const <LiveStream>[];
    final String matchId = _attr(holder, 'content')?.trim() ?? '';
    final String siteGroupId = _attr(holder, 'siteGroupId')?.trim() ?? '';
    final String groupDomain =
        _attr(holder, 'siteGroupSignalDomain')?.trim() ?? '';
    final String siteId = _attr(holder, 'siteId')?.trim() ?? '';
    final String sportId = _attr(holder, 'sportId')?.trim() ?? '';
    final String domain = _decodeBase64(
      _attr(holder, 'signalDomain')?.trim() ?? '',
    );
    if (matchId.isEmpty || domain.isEmpty) return const <LiveStream>[];
    final List<dom.Element> anchors = holder
        .querySelectorAll('a[data-id]')
        .toList(growable: false);
    if (anchors.isEmpty) return const <LiveStream>[];
    final String scheme = domain.contains('://') ? '' : 'https://';
    final bool direct = groupDomain == '3';
    final List<Future<LiveStream?>> tasks = <Future<LiveStream?>>[];
    for (final dom.Element anchor in anchors.take(8)) {
      final String productId = anchor.attributes['data-id']?.trim() ?? '';
      if (productId.isEmpty) continue;
      final String label = _cleanText(anchor.text);
      final String seedUrl = direct
          ? '$scheme$domain/videoProduct/list?matchId=$matchId'
                '&siteGroupId=$siteGroupId&siteId=$siteId&sportId=$sportId'
          : '$scheme$domain/videoProduct/do/id/'
                '${productId}_${matchId}_${siteGroupId}_$groupDomain'
                '_${siteId}_$sportId/';
      tasks.add(
        _resolveJrsSource(
          seedUrl,
          label: label,
          referer: detailUri.toString(),
          direct: direct,
        ),
      );
    }
    final List<LiveStream> resolved = <LiveStream>[];
    final Set<String> seenUrls = <String>{};
    for (final LiveStream? item in await Future.wait(tasks)) {
      if (item != null && seenUrls.add(item.url)) resolved.add(item);
    }
    return resolved;
  }

  /// JRS 系线路的落地页多为第三方 SPA（如 hxrvy）：静态 HTML 只有空壳，
  /// 原生端用隐藏 WebView 渲染后从渲染出的 iframe 中提取真实 m3u8，
  /// 生成直连线路优先播放，网页线路仍保留作兜底。
  Future<List<LiveStream>> _expandJrsPages(List<LiveStream> jrs) async {
    final List<LiveStream> direct = jrs
        .where((LiveStream s) => s.playable)
        .toList(growable: false);
    final List<LiveStream> pages = jrs
        .where((LiveStream s) => !s.playable)
        .toList(growable: false);
    final PageRenderer? renderer = _renderer;
    if (pages.isEmpty || renderer == null || !renderer.isSupported) return jrs;
    final List<LiveStream?> rendered = await Future.wait(
      pages.take(2).map(_resolveRenderedPage),
    );
    final List<LiveStream> result = <LiveStream>[...direct];
    final Set<String> seen = <String>{};
    for (final LiveStream? item in rendered) {
      if (item != null && seen.add(dedupeKey(item.url))) result.add(item);
    }
    result.addAll(pages);
    return result;
  }

  /// 渲染单个 SPA 播放页并提取直连媒体；未命中返回 null。
  Future<LiveStream?> _resolveRenderedPage(LiveStream page) async {
    final Uri? uri = Uri.tryParse(page.url);
    if (uri == null) return null;
    final String? html = await _renderHtml(uri);
    if (html == null || html.isEmpty) return null;
    final List<String> candidates = <String>[];
    for (final String frame in extractIframes(html, uri)) {
      final String? embedded = extractEmbeddedMediaUrl(frame);
      if (embedded != null) candidates.add(embedded);
    }
    candidates.addAll(extractMediaUrls(html, base: page.url));
    for (final String candidate in candidates) {
      final LiveStreamKind kind = detectStreamKind(candidate);
      if (kind == LiveStreamKind.unknown || kind == LiveStreamKind.page) {
        continue;
      }
      final String label = page.label.trim();
      return LiveStream(
        url: candidate,
        kind: kind,
        label: label.isEmpty ? '直连线路' : '$label·直连',
        quality: detectQuality(candidate),
        referer: page.url,
        origin: 'adapter',
      );
    }
    return null;
  }

  Future<LiveStream?> _resolveJrsSource(
    String seedUrl, {
    required String label,
    required String referer,
    required bool direct,
  }) async {
    if (direct) {
      return LiveStream(
        url: seedUrl,
        kind: LiveStreamKind.page,
        label: label,
        referer: referer,
        origin: 'adapter',
      );
    }
    try {
      final Uri uri = Uri.parse(seedUrl);
      final http.Response response = await _http.get(
        uri,
        referer: referer,
        timeout: timeout,
      );
      if (response.statusCode < 200 || response.statusCode >= 400) {
        return null;
      }
      final String body = utf8.decode(response.bodyBytes, allowMalformed: true);
      String? target;
      if (body.trimLeft().startsWith('{')) {
        try {
          final Object? decoded = jsonDecode(body);
          if (decoded is Map) {
            final Object? data = decoded['data'];
            if (data is Map && data['url'] != null) {
              target = data['url'].toString();
            }
          }
        } on Object {
          // 不是合法 JSON 时继续按 HTML 解析。
        }
      }
      target ??= _redirectUrlPattern.firstMatch(body)?.group(1);
      if (target == null || target.trim().isEmpty) {
        final List<String> media = extractMediaUrls(body, base: seedUrl);
        if (media.isEmpty) return null;
        final String url = media.first;
        return LiveStream(
          url: url,
          kind: detectStreamKind(url),
          label: label,
          referer: seedUrl,
          origin: 'adapter',
        );
      }
      String raw = target.trim();
      if (!raw.startsWith('http://') && !raw.startsWith('https://')) {
        raw = raw.replaceFirst(RegExp(r'^(?:f|ht)tps?://'), '');
        raw = 'https://$raw';
      }
      final String? resolved = resolveStreamUrl(raw);
      if (resolved == null) return null;
      final LiveStreamKind detected = detectStreamKind(resolved);
      final LiveStreamKind kind = detected == LiveStreamKind.unknown
          ? LiveStreamKind.page
          : detected;
      final String host = Uri.tryParse(resolved)?.host ?? '';
      final String? userAgent = preferredUserAgentForHost(host);
      return LiveStream(
        url: resolved,
        kind: kind,
        label: label,
        referer: seedUrl,
        origin: 'adapter',
        headers: kind == LiveStreamKind.page && userAgent != null
            ? <String, String>{'User-Agent': userAgent}
            : const <String, String>{},
      );
    } on Object {
      // 单条线路解析失败不影响其余线路。
      return null;
    }
  }

  static Map<String, String> _headersFor(Uri uri) {
    final String? userAgent = preferredUserAgentForHost(uri.host);
    if (userAgent == null) return const <String, String>{};
    // 补全浏览器导航请求头，避免站点按 UA 之外的特征把桌面请求重定向回不可达的移动站。
    return <String, String>{
      'User-Agent': userAgent,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9',
      'Sec-Fetch-Mode': 'navigate',
      'Sec-Fetch-Site': 'none',
      'Sec-Fetch-Dest': 'document',
      'Upgrade-Insecure-Requests': '1',
    };
  }

  /// HTML 解析器会把属性名转成小写，这里做大小写无关读取。
  static String? _attr(dom.Element element, String name) {
    final Map<Object?, String> attributes = element.attributes;
    final String? direct = attributes[name];
    if (direct != null) return direct;
    final String lower = name.toLowerCase();
    for (final MapEntry<Object?, String> entry in attributes.entries) {
      if (entry.key.toString().toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  static String _decodeBase64(String raw) {
    if (raw.isEmpty) return '';
    try {
      return utf8.decode(base64.decode(base64.normalize(raw))).trim();
    } on Object {
      return '';
    }
  }

  /// 判断一段文本是否像一场比赛。
  static bool looksLikeMatch(String text) {
    final String lower = text.toLowerCase();
    final bool hasVs = _vsPattern.hasMatch(text);
    final bool hasClock = _clockPattern.hasMatch(text);
    final bool hasLeague =
        lower.contains('nba') || lower.contains('篮球') || lower.contains('直播');
    if (hasVs && (hasClock || hasLeague || text.length <= 30)) return true;
    if (hasClock && hasLeague) return true;
    return false;
  }

  /// 提取页面标题，用于直接粘贴详情页时的场次名。
  static String? parseTitle(String html) {
    final dom.Document document = html_parser.parse(html);
    final String title = document.querySelector('title')?.text.trim() ?? '';
    return title.isEmpty ? null : title;
  }

  /// 提取内嵌页面地址（iframe / embed）。
  static List<String> extractIframes(String html, Uri baseUri) {
    final dom.Document document = html_parser.parse(html);
    final Set<String> seen = <String>{};
    final List<String> result = <String>[];
    for (final dom.Element element in document.querySelectorAll(
      'iframe[src], embed[src]',
    )) {
      final String? url = resolveStreamUrl(
        element.attributes['src'] ?? '',
        base: baseUri.toString(),
      );
      if (url != null && seen.add(url)) result.add(url);
    }
    return result;
  }

  List<LiveStream> _streamsFromHtml(
    String html,
    Uri pageUri, {
    required String origin,
    String? referer,
  }) {
    final String ref = referer ?? pageUri.toString();
    final List<LiveStream> result = <LiveStream>[];
    int index = 1;
    for (final String url in extractMediaUrls(html, base: pageUri.toString())) {
      final LiveStreamKind kind = detectStreamKind(url);
      if (kind == LiveStreamKind.unknown) continue;
      result.add(
        LiveStream(
          url: url,
          kind: kind,
          label: '线路 ${index++}',
          quality: detectQuality(url),
          referer: ref,
          origin: origin,
        ),
      );
    }
    return result;
  }

  static String _cleanText(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _stripLiveSuffix(String text) {
    return _cleanText(
      text.replaceAll(RegExp(r'\s*(比赛|高清|免费|在线|无插件)?直播\s*$'), ''),
    );
  }

  Future<String> _getText(Uri uri) async {
    try {
      return await _http.getText(
        uri,
        headers: _headersFor(uri),
        timeout: _http.pageTimeout(timeout),
      );
    } on LiveException {
      rethrow;
    } on Object catch (error) {
      throw LiveException(liveErrorText(error));
    }
  }
}
