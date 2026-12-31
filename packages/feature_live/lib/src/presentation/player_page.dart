import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/player/player_engine_factory.dart';
import '../data/session/live_session_store.dart';
import '../domain/entities/live_stream.dart';
import '../domain/entities/playback_state.dart';
import '../domain/repositories/live_site_repository.dart';
import '../utils/live_theme.dart';
import '../utils/live_toast.dart';
import 'player_controller.dart';
import 'widgets/embedded_page_view.dart';
import 'widgets/player_controls.dart';
import 'widgets/stream_tile.dart';

/// 极简播放页：进入即播，只保留播放/暂停、线路切换、全屏与返回。
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.startIndex});

  final int startIndex;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final PlayerController _controller;
  late final LiveSessionStore _store;

  bool _controlsVisible = true;
  bool _fullscreen = false;
  Timer? _hideTimer;
  String? _lastNotice;
  String? _lastStreamUrl;
  PlaybackPhase? _lastPhase;

  /// 非全屏只允许竖屏；进入全屏时才临时切到横屏，退出全屏/退出页面立刻恢复竖屏。
  static const List<DeviceOrientation> _portraitOnly = <DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ];
  static const List<DeviceOrientation> _landscapeOnly = <DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _store = locator.locate<LiveSessionStore>();
    _controller = PlayerController(
      engine: createPlaybackEngine(),
      streams: _store.streams,
      startIndex: widget.startIndex,
      siteRepository: locator.locate<LiveSiteRepository>(),
      matchKey: _store.match?.key ?? '',
    )..addListener(_onChanged);
    _controller.start();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    unawaited(_restoreSystemUi());
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    final String? notice = _controller.notice;
    if (notice != null && notice != _lastNotice) {
      _lastNotice = notice;
      _controller.clearNotice();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) liveToast(context, notice);
      });
    }
    final LiveStream? current = _controller.current;
    if (current != null && current.url != _lastStreamUrl) {
      _lastStreamUrl = current.url;
      _store
        ..setStreams(_controller.streams)
        ..setSelected(current);
    }
    final PlaybackSnapshot snapshot = _controller.snapshot;
    if (snapshot.phase != _lastPhase) {
      _lastPhase = snapshot.phase;
      if (snapshot.isPlaying) {
        // 网页兜底由内嵌页面接管手势，控制条常显，保证返回与切换线路始终可点。
        if (current == null || current.playable) _scheduleHide();
      } else {
        // 开播、缓冲、暂停、结束、出错时都让控制条可见，
        // 避免画面停住后控件已隐藏、用户看到黑屏且无法操作。
        _hideTimer?.cancel();
        _controlsVisible = true;
      }
    }
    setState(() {});
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  Future<void> _togglePlay() async {
    if (_controller.current?.playable == false) return;
    setState(() => _controlsVisible = true);
    _scheduleHide();
    await _controller.togglePlay();
  }

  Future<void> _toggleMute() async {
    setState(() => _controlsVisible = true);
    _scheduleHide();
    await _controller.toggleMute();
  }

  Future<void> _toggleFullscreen() async {
    final bool next = !_fullscreen;
    setState(() {
      _fullscreen = next;
      _controlsVisible = true;
    });
    _scheduleHide();
    if (next) {
      await SystemChrome.setPreferredOrientations(_landscapeOnly);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await _restoreSystemUi();
    }
  }

  /// 非全屏只允许竖屏：退出全屏或退出播放页时必须锁定竖屏，
  /// 否则当前横屏方向会被系统保留，整个 App 都会停在横屏。
  Future<void> _restoreSystemUi() async {
    await SystemChrome.setPreferredOrientations(_portraitOnly);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  Future<void> _openStreams() async {
    _hideTimer?.cancel();
    final List<LiveStream> streams = _controller.streams;
    if (streams.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: LiveColors.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '切换线路',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: LiveColors.textMain,
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(sheetContext).pop(),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Text(
                        '关闭',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: LiveColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.6,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: streams.length,
                  itemBuilder: (BuildContext context, int index) {
                    final LiveStream stream = streams[index];
                    return StreamTile(
                      stream: stream,
                      isLastGood: index == _controller.currentIndex,
                      badgeText: '当前',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        setState(() => _controlsVisible = true);
                        _scheduleHide();
                        _controller.switchTo(index);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 取线路指定的 User-Agent（忽略大小写），供内嵌网页按站点要求打开。
  static String? _userAgentOf(LiveStream stream) {
    for (final MapEntry<String, String> entry in stream.headers.entries) {
      if (entry.key.toLowerCase() == 'user-agent') {
        final String value = entry.value.trim();
        return value.isEmpty ? null : value;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final PlaybackSnapshot snapshot = _controller.snapshot;
    final LiveStream? stream = _controller.current;
    final bool embedded = stream != null && !stream.playable;
    return AppPage(
      backgroundColor: LiveColors.playerBg,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (embedded)
              Positioned.fill(
                child: EmbeddedPageView(
                  key: ValueKey<String>(stream.url),
                  url: stream.url,
                  userAgent: _userAgentOf(stream),
                ),
              )
            else if (snapshot.phase != PlaybackPhase.idle && !snapshot.isError)
              Center(
                child: AspectRatio(
                  aspectRatio: snapshot.aspectRatio,
                  child: _controller.buildView(),
                ),
              ),
            if (!embedded && snapshot.isBusy)
              const Center(
                child: CupertinoActivityIndicator(
                  radius: 16,
                  color: Colors.white,
                ),
              ),
            if (!embedded && snapshot.isError) _buildError(snapshot, stream),
            if (embedded && _controller.lastFailure != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 64,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '直连失败原因：${_controller.lastFailure}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
            if (_controlsVisible) ..._buildChrome(snapshot, stream),
          ],
        ),
      ),
    );
  }

  Widget _buildError(PlaybackSnapshot snapshot, LiveStream? stream) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.white70,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              snapshot.error ?? '播放失败',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '当前线路：${stream?.displayLabel ?? '-'}'
              '（${_controller.currentIndex + 1}/${_controller.streamCount}）',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FilledButton(
                  onPressed: _controller.retry,
                  style: FilledButton.styleFrom(
                    backgroundColor: LiveColors.primary,
                    minimumSize: const Size(88, 40),
                  ),
                  child: const Text('重试'),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: _openStreams,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    minimumSize: const Size(96, 40),
                  ),
                  child: const Text('切换线路'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildChrome(PlaybackSnapshot snapshot, LiveStream? stream) {
    if (stream == null) return const <Widget>[];
    return <Widget>[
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
                Colors.black.withValues(alpha: 0.66),
                Colors.transparent,
              ],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 18),
          child: Row(
            children: <Widget>[
              const AppBackButton(color: Colors.white),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  stream.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (stream.quality.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    stream.quality,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: PlayerControls(
          isPlaying: snapshot.isPlaying,
          busy: snapshot.isBusy,
          fullscreen: _fullscreen,
          embedded: !stream.playable,
          muted: snapshot.volume <= 0,
          onToggleMute: _toggleMute,
          onTogglePlay: _togglePlay,
          onOpenStreams: _openStreams,
          onToggleFullscreen: _toggleFullscreen,
        ),
      ),
    ];
  }
}
