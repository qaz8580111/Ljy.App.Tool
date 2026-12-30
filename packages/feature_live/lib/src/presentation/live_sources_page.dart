import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/session/live_session_store.dart';
import '../data/sniffer/webview_stream_sniffer.dart';
import '../domain/entities/live_match.dart';
import '../domain/entities/live_stream.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/repositories/live_stream_repository.dart';
import '../domain/services/page_media_resolver.dart';
import '../domain/services/stream_sniffer.dart';
import '../utils/live_theme.dart';
import 'live_sources_controller.dart';
import 'widgets/sniffer_web_view.dart';
import 'widgets/stream_tile.dart';

/// 线路聚合页：静态解析 + 隐藏 WebView 嗅探并行，点击线路直接进播放页。
class LiveSourcesPage extends StatefulWidget {
  const LiveSourcesPage({super.key, required this.match});

  final LiveMatch match;

  @override
  State<LiveSourcesPage> createState() => _LiveSourcesPageState();
}

class _LiveSourcesPageState extends State<LiveSourcesPage> {
  late final LiveSourcesController _controller;
  late final RouteService _router;
  late final LiveSessionStore _store;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _router = locator.locate<RouteService>();
    _store = locator.locate<LiveSessionStore>();
    _store.setMatch(widget.match);
    _controller = LiveSourcesController(
      match: widget.match,
      repository: locator.locate<LiveStreamRepository>(),
      siteRepository: locator.locate<LiveSiteRepository>(),
      sniffer: locator.locate<StreamSniffer>(),
      resolver: locator.locate<PageMediaResolver>(),
    )..addListener(_onChanged);
    _controller.start();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _play(LiveStream stream) async {
    await _controller.rememberSelection(stream);
    final List<LiveStream> playerStreams = _controller.playerStreams;
    int index = playerStreams.indexWhere(
      (LiveStream item) => item.url == stream.url,
    );
    if (index < 0) index = 0;
    _store
      ..setStreams(playerStreams)
      ..setSelected(stream);
    if (!mounted) return;
    await _router.push<void>(AppRoutes.livePlayer(index: index));
    await _controller.syncLastGood();
  }

  Future<void> _openInteractive() async {
    await _router.push<void>(
      AppRoutes.liveSniffer(
        matchUrl: widget.match.detailUrl,
        title: widget.match.title,
      ),
    );
    if (!mounted) return;
    final List<LiveStream> captured = _store.takeCaptured();
    if (captured.isNotEmpty) {
      await _controller.mergeCaptured(captured);
    }
    await _controller.syncLastGood();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '线路',
      backgroundColor: LiveColors.bg,
      navigationBarColor: Colors.white,
      actions: <Widget>[
        IconButton(
          tooltip: '手动捕获',
          onPressed: _openInteractive,
          icon: const Icon(
            Icons.travel_explore_rounded,
            size: 21,
            color: LiveColors.textMain,
          ),
        ),
        IconButton(
          tooltip: '重新抓取',
          onPressed: _controller.loadingStatic ? null : _controller.refresh,
          icon: const Icon(
            Icons.refresh_rounded,
            size: 21,
            color: LiveColors.textMain,
          ),
        ),
      ],
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          final double height = constraints.maxHeight;
          final StreamSniffSession? session = _controller.session;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: <Widget>[
              Positioned.fill(child: _buildContent()),
              // 隐藏嗅探：全尺寸布局保证页面按正常视口渲染，移出可视区域避免干扰。
              if (session is WebViewSniffSession && session.isSupported)
                Positioned(
                  left: -width - 20,
                  top: 0,
                  width: width,
                  height: height,
                  child: IgnorePointer(
                    child: SnifferWebView(
                      key: ValueKey<StreamSniffSession>(session),
                      session: session,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent() {
    final List<LiveStream> streams = _controller.streams;
    final int aliveCount = streams
        .where((LiveStream item) => item.alive != false)
        .length;
    final String origin = widget.match.origin.isEmpty
        ? widget.match.host
        : widget.match.origin;
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: LiveColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.match.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: LiveColors.textMain,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.sports_basketball_outlined,
                      size: 14,
                      color: LiveColors.textHint,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        <String>[
                          if (origin.isNotEmpty) origin,
                          if (widget.match.startTimeText.isNotEmpty)
                            widget.match.startTimeText,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: LiveColors.textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(
            title: '直播源（$aliveCount/${streams.length}）',
            trailing: _controller.sniffing ? const _SniffingHint() : null,
          ),
          ..._buildList(streams),
        ],
      ),
    );
  }

  List<Widget> _buildList(List<LiveStream> streams) {
    if (_controller.loadingStatic && streams.isEmpty) {
      return const <Widget>[
        SizedBox(
          height: 220,
          child: StateView.loading(message: '正在解析线路…'),
        ),
      ];
    }
    if (streams.isEmpty) {
      final bool hasError = _controller.error != null;
      final List<LiveStream> fallback = _controller.fallbackStreams;
      if (fallback.isNotEmpty) {
        return <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _controller.sniffing
                  ? '正在探测直连线路，也可先使用网页兜底播放'
                  : '未解析到直连媒体，可使用网页兜底播放（直连线路恢复后会自动优先直连）',
              style: const TextStyle(fontSize: 12, color: LiveColors.textSub),
            ),
          ),
          ...fallback.map(
            (LiveStream stream) => StreamTile(
              key: ValueKey<String>(stream.url),
              stream: stream,
              isLastGood: false,
              onTap: () => _play(stream),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              onPressed: _openInteractive,
              icon: const Icon(
                Icons.travel_explore_rounded,
                size: 16,
                color: LiveColors.primary,
              ),
              label: const Text(
                '手动捕获更多线路',
                style: TextStyle(fontSize: 13, color: LiveColors.primary),
              ),
            ),
          ),
        ];
      }
      return <Widget>[
        SizedBox(
          height: 250,
          child: StateView(
            type: hasError ? AppStateType.error : AppStateType.empty,
            title: hasError ? '解析失败' : '暂未发现可播放线路',
            message:
                _controller.error ??
                (_controller.sniffing
                    ? '正在从播放页中解析直连媒体地址，请稍候…'
                    : '未解析到可直接播放的媒体（m3u8 / flv / mp4），可更换直播源、重试，或手动捕获'),
            actionLabel: _controller.sniffing ? null : '手动捕获线路',
            onAction: _controller.sniffing ? null : _openInteractive,
          ),
        ),
      ];
    }
    return <Widget>[
      ...streams.map(
        (LiveStream stream) => StreamTile(
          key: ValueKey<String>(stream.url),
          stream: stream,
          isLastGood: _controller.isLastGood(stream),
          onTap: () => _play(stream),
        ),
      ),
      const SizedBox(height: 4),
      if (_controller.sniffing)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(child: _SniffingHint()),
        )
      else
        Center(
          child: TextButton.icon(
            onPressed: _openInteractive,
            icon: const Icon(
              Icons.travel_explore_rounded,
              size: 16,
              color: LiveColors.primary,
            ),
            label: const Text(
              '手动捕获更多线路',
              style: TextStyle(fontSize: 13, color: LiveColors.primary),
            ),
          ),
        ),
    ];
  }
}

class _SniffingHint extends StatelessWidget {
  const _SniffingHint();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 12,
          height: 12,
          child: CupertinoActivityIndicator(radius: 6),
        ),
        SizedBox(width: 6),
        Text(
          '嗅探中',
          style: TextStyle(fontSize: 12, color: LiveColors.textSub),
        ),
      ],
    );
  }
}
