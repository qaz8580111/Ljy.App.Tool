import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/session/live_session_store.dart';
import '../data/sniffer/webview_stream_sniffer.dart';
import '../domain/entities/live_match.dart';
import '../domain/entities/live_stream.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/services/stream_sniffer.dart';
import '../utils/live_theme.dart';
import 'widgets/sniffer_web_view.dart';

/// 手动捕获页：把真实网页展示出来，用户在网页里点播放，自动捕获媒体地址。
class LiveSnifferPage extends StatefulWidget {
  const LiveSnifferPage({super.key, required this.match});

  final LiveMatch match;

  @override
  State<LiveSnifferPage> createState() => _LiveSnifferPageState();
}

class _LiveSnifferPageState extends State<LiveSnifferPage> {
  late final RouteService _router;
  late final LiveSessionStore _store;
  late final LiveSiteRepository _siteRepository;
  late final StreamSniffSession _session;
  StreamSubscription<LiveStream>? _subscription;
  List<LiveStream> _captured = const <LiveStream>[];

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _router = locator.locate<RouteService>();
    _store = locator.locate<LiveSessionStore>()..setMatch(widget.match);
    _siteRepository = locator.locate<LiveSiteRepository>();
    final Uri? pageUri = Uri.tryParse(widget.match.detailUrl);
    if (pageUri == null) {
      _session = _UnsupportedSession();
      return;
    }
    _session = locator.locate<StreamSniffer>().createSession(
      pageUri,
      timeout: const Duration(seconds: 90),
    );
    _store.setCaptured(const <LiveStream>[]);
    _subscription = _session.captured.listen((LiveStream stream) {
      if (!mounted) return;
      setState(() {
        _captured = <LiveStream>[..._captured, stream];
      });
      _store.setCaptured(_captured);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _session.dispose();
    super.dispose();
  }

  Future<void> _play(LiveStream stream) async {
    final List<LiveStream> list = <LiveStream>[
      stream,
      ..._captured.where((LiveStream item) => item.url != stream.url),
    ];
    _store
      ..setStreams(list)
      ..setSelected(stream)
      ..setCaptured(_captured);
    await _siteRepository.rememberGoodStream(widget.match.key, stream.url);
    if (!mounted) return;
    await _router.push<void>(AppRoutes.livePlayer(index: 0));
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      backgroundColor: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (_session is WebViewSniffSession && _session.isSupported)
            SnifferWebView(session: _session)
          else
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  '当前平台不支持网页嗅探，请返回使用「重新抓取」',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.72),
                    Colors.transparent,
                  ],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 18),
              child: Row(
                children: <Widget>[
                  const AppBackButton(color: Colors.white),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      '手动捕获 · 点网页里的播放按钮',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _router.pop<void>(),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 36),
                    ),
                    child: const Text(
                      '完成',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: _captured.isEmpty
                ? const _CaptureHint()
                : _CapturedPanel(streams: _captured, onPlay: _play),
          ),
        ],
      ),
    );
  }
}

class _CaptureHint extends StatelessWidget {
  const _CaptureHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        '正在监听页面请求，捕获到直播源后会自动出现在这里',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
      ),
    );
  }
}

class _CapturedPanel extends StatelessWidget {
  const _CapturedPanel({required this.streams, required this.onPlay});

  final List<LiveStream> streams;
  final ValueChanged<LiveStream> onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xF21D2129),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '已捕获 ${streams.length} 条线路，点一条直接播放',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.32,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: streams.length,
              itemBuilder: (BuildContext context, int index) {
                final LiveStream stream = streams[index];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onPlay(stream),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 9,
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: LiveColors.primary.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            stream.kindLabel,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF8FB4FF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                stream.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                stream.host,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Color(0xFF8FB4FF),
                          size: 26,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 地址非法时的占位会话，保证页面结构统一。
class _UnsupportedSession implements StreamSniffSession {
  @override
  Stream<LiveStream> get captured => const Stream<LiveStream>.empty();

  @override
  Future<List<LiveStream>> get done async => const <LiveStream>[];

  @override
  bool get isSupported => false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
