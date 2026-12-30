import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/entities/live_match.dart';
import '../domain/entities/live_stream.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/repositories/live_stream_repository.dart';
import '../domain/services/page_media_resolver.dart';
import '../domain/services/stream_sniffer.dart';
import '../utils/live_error.dart';
import '../utils/stream_url_utils.dart';

/// 线路聚合控制器：静态解析、WebView 嗅探与网页播放页解析协同，增量合并、去重、探活。
///
/// [streams] 只保留可直接交给播放器的直连媒体（m3u8 / flv / mp4）。
/// [fallbackStreams] 保存网页型线路（[LiveStreamKind.page]），只作为最后兜底：
/// - 原生端用隐藏 WebView 逐个加载播放页，嗅探真实 m3u8/flv 合并进 [streams]；
/// - Web 预览交给 [PageMediaResolver]（本地代理无头浏览器）解析出直连媒体地址；
/// - 播放页优先播放直连线路，全部失效/异常时才使用网页兜底（内嵌页面展示）。
class LiveSourcesController extends ChangeNotifier {
  LiveSourcesController({
    required this._match,
    required this._repository,
    required this._siteRepository,
    required this._sniffer,
    required this._resolver,
  });

  final LiveMatch _match;
  final LiveStreamRepository _repository;
  final LiveSiteRepository _siteRepository;
  final StreamSniffer _sniffer;
  final PageMediaResolver _resolver;

  List<LiveStream> streams = const <LiveStream>[];

  /// 网页兜底线路：仅在全部直连线路失效/异常时由播放页使用。
  List<LiveStream> fallbackStreams = const <LiveStream>[];
  bool loadingStatic = false;
  bool sniffing = false;
  String? error;
  String? lastGoodUrl;
  StreamSniffSession? session;

  Timer? _mergeDebounce;
  Future<void> _mergeQueue = Future<void>.value();
  bool _disposed = false;
  int _generation = 0;

  /// 交给播放页的完整线路顺序：直连媒体在前，网页兜底垫底。
  List<LiveStream> get playerStreams => <LiveStream>[
    ...streams,
    ...fallbackStreams.where(
      (LiveStream page) => !streams.any((LiveStream s) => s.url == page.url),
    ),
  ];

  /// 静态解析与嗅探同时启动：静态站几百毫秒出结果，动态站靠嗅探兜底。
  Future<void> start() async {
    final int gen = _generation;
    error = null;
    loadingStatic = true;
    notifyListeners();
    lastGoodUrl = await _siteRepository.lastGoodUrl(_match.key);
    if (_disposed || gen != _generation) return;
    _startDetailSniffing(gen);
    List<LiveStream> parsed = const <LiveStream>[];
    try {
      parsed = await _repository.fetchStreams(_match);
      if (_disposed || gen != _generation) return;
      // 只展示可直接播放的直连媒体；网页型线路留在解析队列里。
      final List<LiveStream> direct = parsed
          .where((LiveStream s) => s.playable)
          .toList(growable: false);
      if (direct.isNotEmpty) {
        // 与嗅探结果串行合并，避免详情页嗅探先返回时覆盖适配器解析出的直连线路。
        await _merge(direct);
        if (_disposed || gen != _generation) return;
      }
    } on Object catch (failure) {
      if (!_disposed && gen == _generation) error = liveErrorText(failure);
    } finally {
      if (!_disposed && gen == _generation) {
        loadingStatic = false;
        notifyListeners();
      }
    }
    if (_disposed || gen != _generation) return;
    final List<LiveStream> pages = parsed
        .where((LiveStream s) => !s.playable)
        .toList(growable: false);
    // origin == 'page' 是站点首页等纯网页兜底，没有播放器可供嗅探。
    final List<LiveStream> sniffablePages = pages
        .where((LiveStream s) => s.origin != 'page')
        .toList(growable: false);
    // 记录网页兜底线路：只在全部直连线路失效/异常时使用。
    if (pages.isNotEmpty) {
      fallbackStreams = pages
          .map(
            (LiveStream page) => page.label.trim().isEmpty
                ? page.copyWith(label: '网页兜底')
                : page,
          )
          .toList(growable: false);
    } else if (parsed.isEmpty && error == null) {
      // 详情页本身就是 JS 播放页（如鲸鱼直播）：既作为解析入口，也作为网页兜底。
      fallbackStreams = <LiveStream>[
        LiveStream(
          url: _match.detailUrl,
          kind: LiveStreamKind.page,
          label: '网页兜底',
          origin: 'page',
        ),
      ];
    } else {
      fallbackStreams = const <LiveStream>[];
    }
    notifyListeners();
    if (_resolver.isSupported) {
      if (parsed.isEmpty) {
        if (error != null) return;
        // 详情页本身就是 JS 播放页（如鲸鱼直播）：交给解析器直接打开详情页捕获流地址。
        final LiveStream page = LiveStream(
          url: _match.detailUrl,
          kind: LiveStreamKind.page,
          label: '网页线路',
          origin: 'page',
        );
        await _resolvePageStreams(<LiveStream>[page], gen);
        return;
      }
      if (sniffablePages.isNotEmpty) {
        await _resolvePageStreams(sniffablePages, gen);
      }
      return;
    }
    if (sniffablePages.isNotEmpty) await _sniffPageStreams(sniffablePages, gen);
  }

  /// Web 预览：把网页播放页批量解析为直连媒体，命中后增量合并进 [streams]。
  Future<void> _resolvePageStreams(List<LiveStream> pages, int gen) async {
    final List<LiveStream> queue = pages
        .where((LiveStream s) => !s.playable)
        .take(4)
        .toList(growable: false);
    if (queue.isEmpty) return;
    sniffing = true;
    notifyListeners();
    int cursor = 0;
    // 串行化合并，避免并发解析同时改写线路列表；每条命中后立即刷新界面。
    Future<void> mergeChain = Future<void>.value();
    Future<void> worker() async {
      while (true) {
        if (_disposed || gen != _generation) return;
        if (cursor >= queue.length) return;
        final LiveStream page = queue[cursor++];
        final List<LiveStream> items = await _resolver.resolve(page);
        final List<LiveStream> playableItems = items
            .where((LiveStream s) => s.playable)
            .toList(growable: false);
        if (playableItems.isEmpty) continue;
        mergeChain = mergeChain.then((_) async {
          if (_disposed || gen != _generation) return;
          try {
            streams = await _repository.mergeStreams(
              playableItems,
              existing: streams,
              matchKey: _match.key,
            );
          } on Object {
            // 合并失败时保留原有线路列表。
          }
          if (_disposed || gen != _generation) return;
          notifyListeners();
        });
      }
    }

    await Future.wait(<Future<void>>[worker(), worker()]);
    await mergeChain;
    if (_disposed || gen != _generation) return;
    sniffing = false;
    notifyListeners();
  }

  void _startDetailSniffing(int gen) {
    final Uri? uri = Uri.tryParse(_match.detailUrl);
    if (uri == null || _isApiDetail(uri)) return;
    _attach(
      _sniffer.createSession(
        uri,
        userAgent: preferredUserAgentForHost(uri.host),
      ),
      gen,
    );
  }

  /// JSON 接口或直连媒体地址不是可嗅探的播放页，加载到 WebView 只会把 JSON 文本里的
  /// 地址误当成嗅探线路（如 021anlan 的详情接口）。
  static bool _isApiDetail(Uri uri) {
    final String path = uri.path.toLowerCase();
    return path.contains('/prod-api/') ||
        path.contains('/api/') ||
        path.endsWith('.json') ||
        detectStreamKind(uri.toString()) != LiveStreamKind.unknown;
  }

  void _attach(
    StreamSniffSession created,
    int gen, {
    bool mergeOnDone = true,
    String labelPrefix = '',
  }) {
    session = created;
    if (!created.isSupported) {
      sniffing = false;
      notifyListeners();
      return;
    }
    sniffing = true;
    notifyListeners();
    LiveStream withPrefix(LiveStream stream) {
      if (labelPrefix.isEmpty) return stream;
      return stream.copyWith(
        label: stream.label.isEmpty
            ? labelPrefix
            : '$labelPrefix · ${stream.label}',
      );
    }

    created.captured.listen((LiveStream stream) {
      if (_disposed || gen != _generation) return;
      _mergeDebounce?.cancel();
      _mergeDebounce = Timer(
        const Duration(milliseconds: 500),
        () => _merge(<LiveStream>[withPrefix(stream)]),
      );
    });
    created.done.then((List<LiveStream> all) async {
      if (_disposed || gen != _generation) return;
      _mergeDebounce?.cancel();
      if (mergeOnDone && all.isNotEmpty) {
        await _merge(all.map(withPrefix).toList(growable: false));
      }
      if (_disposed || gen != _generation) return;
      if (session != created) return;
      sniffing = false;
      notifyListeners();
    }).catchError((Object _) {
      if (_disposed || gen != _generation) return;
      if (session != created) return;
      sniffing = false;
      notifyListeners();
    });
  }

  /// 网页线路可携带专用 User-Agent（部分播放页对移动 UA 只展示聊天室）。
  String? _pageUserAgent(LiveStream page) {
    for (final MapEntry<String, String> entry in page.headers.entries) {
      if (entry.key.toLowerCase() == 'user-agent') {
        final String value = entry.value.trim();
        if (value.isNotEmpty) return value;
      }
    }
    return null;
  }

  /// 网页型线路深度嗅探：逐个加载播放页，捕获真实媒体地址并合并进列表。
  Future<void> _sniffPageStreams(List<LiveStream> pages, int gen) async {
    final List<LiveStream> queue = <LiveStream>[];
    final Set<String> seenUrls = <String>{};
    for (final LiveStream page in pages) {
      if (page.playable || !seenUrls.add(page.url)) continue;
      queue.add(page);
      if (queue.length >= 4) break;
    }
    if (queue.isEmpty) return;
    // 详情页嗅探对网页型线路没有意义，先停掉。
    await session?.dispose();
    if (_disposed || gen != _generation) return;
    session = null;
    for (final LiveStream page in queue) {
      if (_disposed || gen != _generation) return;
      final Uri? uri = Uri.tryParse(page.url);
      if (uri == null) continue;
      final StreamSniffSession created = _sniffer.createSession(
        uri,
        timeout: const Duration(seconds: 18),
        userAgent: _pageUserAgent(page),
      );
      if (!created.isSupported) {
        sniffing = false;
        notifyListeners();
        return;
      }
      final String prefix = page.label.isEmpty ? '网页线路' : page.label;
      _attach(created, gen, mergeOnDone: false, labelPrefix: prefix);
      final List<LiveStream> captured = await created.done;
      if (_disposed || gen != _generation) return;
      if (captured.isNotEmpty) {
        final List<LiveStream> labeled = captured
            .map(
              (LiveStream s) => s.copyWith(
                label: s.label.isEmpty ? prefix : '$prefix · ${s.label}',
              ),
            )
            .toList(growable: false);
        await _merge(labeled);
      }
      await created.dispose();
      if (session == created) session = null;
    }
    if (_disposed || gen != _generation) return;
    sniffing = false;
    notifyListeners();
  }

  Future<void> _merge(List<LiveStream> incoming) {
    final List<LiveStream> playable = incoming
        .where((LiveStream s) => s.playable)
        .toList(growable: false);
    _mergeQueue = _mergeQueue.then((_) async {
      if (_disposed || playable.isEmpty) return;
      try {
        final List<LiveStream> merged = await _repository.mergeStreams(
          playable,
          existing: streams,
          matchKey: _match.key,
        );
        if (_disposed) return;
        streams = merged;
        notifyListeners();
      } on Object {
        // 合并失败不打断已有列表。
      }
    });
    return _mergeQueue;
  }

  /// 合并手动捕获页带回的线路。
  Future<void> mergeCaptured(List<LiveStream> incoming) => _merge(incoming);

  Future<void> refresh() async {
    _generation++;
    await session?.dispose();
    session = null;
    sniffing = false;
    streams = const <LiveStream>[];
    fallbackStreams = const <LiveStream>[];
    await start();
  }

  /// 选中线路：直连线路置顶并记忆为该场次上次可用线路；网页兜底仅作为兜底。
  Future<void> rememberSelection(LiveStream stream) async {
    if (!stream.playable) {
      notifyListeners();
      return;
    }
    lastGoodUrl = stream.url;
    streams = <LiveStream>[
      stream,
      ...streams.where((LiveStream item) => item.url != stream.url),
    ];
    notifyListeners();
    await _siteRepository.rememberGoodStream(_match.key, stream.url);
  }

  /// 从播放页返回后同步最新可用线路并置顶。
  Future<void> syncLastGood() async {
    final String? url = await _siteRepository.lastGoodUrl(_match.key);
    if (_disposed) return;
    lastGoodUrl = url;
    if (url != null) {
      final int index = streams.indexWhere(
        (LiveStream item) => dedupeKey(item.url) == dedupeKey(url),
      );
      if (index > 0) {
        final LiveStream picked = streams[index];
        streams = <LiveStream>[
          picked,
          ...streams.where((LiveStream item) => item.url != picked.url),
        ];
      }
    }
    notifyListeners();
  }

  bool isLastGood(LiveStream stream) {
    final String? good = lastGoodUrl;
    if (good == null || good.isEmpty) return false;
    return dedupeKey(stream.url) == dedupeKey(good);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _mergeDebounce?.cancel();
    session?.dispose();
    super.dispose();
  }
}
