import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/entities/live_stream.dart';
import '../domain/entities/playback_state.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/services/stream_playback_engine.dart';

/// 播放控制器：状态机 + 失败自动切换下一条线路 + 记忆可用线路。
class PlayerController extends ChangeNotifier {
  PlayerController({
    required this._engine,
    required List<LiveStream> streams,
    required int startIndex,
    required this._siteRepository,
    required this._matchKey,
  }) : _streams = List<LiveStream>.of(streams) {
    _order = _buildOrder(_streams, startIndex);
    _subscription = _engine.snapshots.listen(_onSnapshot);
  }

  final StreamPlaybackEngine _engine;
  final LiveSiteRepository _siteRepository;
  final String _matchKey;
  final List<LiveStream> _streams;

  late final List<int> _order;
  StreamSubscription<PlaybackSnapshot>? _subscription;

  PlaybackSnapshot snapshot = const PlaybackSnapshot();
  int currentIndex = 0;
  String? notice;

  /// 最近一次直连线路失败的原因（用于网页兜底时展示诊断信息）。
  String? lastFailure;
  int _attempt = 0;
  bool _opening = false;
  bool _disposed = false;

  LiveStream? get current => currentIndex >= 0 && currentIndex < _streams.length
      ? _streams[currentIndex]
      : null;

  List<LiveStream> get streams => List<LiveStream>.unmodifiable(_streams);

  int get streamCount => _streams.length;

  Widget buildView() => _engine.buildView();

  /// 尝试顺序：首选线路 → 存活且可播放 → 其余线路（失效垫底）。
  static List<int> _buildOrder(List<LiveStream> streams, int startIndex) {
    final List<int> order = <int>[];
    final List<int> rest = <int>[];
    for (int i = 0; i < streams.length; i++) {
      if (i == startIndex) {
        order.add(i);
      } else {
        rest.add(i);
      }
    }
    rest.sort((int a, int b) {
      final LiveStream sa = streams[a];
      final LiveStream sb = streams[b];
      final int deadA = sa.alive == false ? 1 : 0;
      final int deadB = sb.alive == false ? 1 : 0;
      if (deadA != deadB) return deadA.compareTo(deadB);
      final int playableA = sa.playable ? 0 : 1;
      final int playableB = sb.playable ? 0 : 1;
      return playableA.compareTo(playableB);
    });
    order.addAll(rest);
    return order;
  }

  Future<void> start() async {
    if (_order.isEmpty) {
      notice = '暂无可播放线路';
      notifyListeners();
      return;
    }
    await _open(_order.first, auto: false);
  }

  Future<void> _open(int index, {required bool auto}) async {
    if (_disposed || _opening) return;
    if (index < 0 || index >= _streams.length) return;
    _opening = true;
    currentIndex = index;
    final LiveStream stream = _streams[index];
    notice = auto ? '线路不可用，已自动切换到「${stream.displayLabel}」' : null;
    notifyListeners();
    try {
      if (!stream.playable) {
        // 网页兜底：直连线路全部失效/异常时才走到这里，关闭播放内核后内嵌展示来源页。
        await _engine.close();
        if (_disposed) return;
        snapshot = const PlaybackSnapshot(
          phase: PlaybackPhase.playing,
          aspectRatio: 16 / 9,
        );
        final String? reason = lastFailure;
        notice = auto
            ? (reason == null
                  ? '直连线路不可用，已切换为网页兜底播放'
                  : '直连不可用（$reason），已切换为网页兜底播放')
            : '正在使用网页兜底播放';
        notifyListeners();
        return;
      }
      // FLV 需要先经本机中继重封装成 HLS / Web 端拉流缓冲，首帧耗时更长；
      // 大 GOP 流（如 8 秒一个关键帧）需要等待 2 个分片才能起播。
      final Duration openTimeout = stream.kind == LiveStreamKind.flv
          ? const Duration(seconds: 30)
          : const Duration(seconds: 8);
      await _engine.open(stream, timeout: openTimeout);
      if (_disposed) return;
      await _siteRepository.rememberGoodStream(_matchKey, stream.url);
    } on Object catch (failure) {
      if (_disposed) return;
      _opening = false;
      lastFailure = _failureText(failure);
      await _switchNext(auto: true);
      return;
    } finally {
      _opening = false;
    }
  }

  static String _failureText(Object failure) {
    if (failure is StateError) {
      final String message = failure.message.trim();
      if (message.isNotEmpty) return message;
    }
    if (failure is TimeoutException) return '线路加载超时';
    final String text = failure.toString().trim();
    if (text.isEmpty) return '线路加载失败';
    return text.length > 100 ? text.substring(0, 100) : text;
  }

  Future<void> _switchNext({required bool auto}) async {
    if (_disposed || _opening) return;
    _attempt++;
    if (_attempt < _order.length) {
      await _open(_order[_attempt], auto: auto);
      return;
    }
    final bool hasFallback = _streams.any((LiveStream s) => !s.playable);
    notice = hasFallback ? '全部线路及网页兜底均无法播放，请更换站点或手动捕获' : '全部线路均无法播放，请更换站点或手动捕获';
    notifyListeners();
  }

  void _onSnapshot(PlaybackSnapshot next) {
    if (_disposed) return;
    snapshot = next;
    notifyListeners();
    // 播放过程中出错：自动切下一条；打开阶段的错误由 _open 的 catch 处理。
    if (next.isError && !_opening) {
      final String? error = next.error;
      if (error != null && error.trim().isNotEmpty) {
        lastFailure = error.trim();
      }
      unawaited(_switchNext(auto: true));
    }
  }

  Future<void> switchTo(int index) async {
    if (_disposed || index < 0 || index >= _streams.length) return;
    final int orderIndex = _order.indexOf(index);
    _attempt = orderIndex < 0 ? 0 : orderIndex;
    await _open(index, auto: false);
  }

  Future<void> retry() async {
    if (_disposed) return;
    final int index = currentIndex;
    final int orderIndex = _order.indexOf(index);
    _attempt = orderIndex < 0 ? 0 : orderIndex;
    await _open(index, auto: false);
  }

  Future<void> togglePlay() async {
    if (snapshot.isPlaying) {
      await _engine.pause();
    } else {
      await _engine.play();
    }
  }

  /// 静音/取消静音：Web 浏览器拦截自动播放时会先静音起播，用户可在这里恢复声音。
  Future<void> toggleMute() async {
    await _engine.setVolume(snapshot.volume > 0 ? 0 : 1);
  }

  void clearNotice() {
    notice = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    unawaited(_engine.dispose());
    super.dispose();
  }
}
