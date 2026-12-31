import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../domain/entities/live_stream.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/services/stream_playback_engine.dart';
import '../../utils/stream_url_utils.dart';
import 'flv/flv_hls_relay.dart';

/// video_player 播放内核：iOS 走系统 AVPlayer，HLS 原生硬解、体积几乎零增量。
///
/// FLV 线路先经本机 [FlvHlsRelay] 重封装成 HLS 再交给 AVPlayer，
/// 因此不支持 FLV 的 iPhone 也能用系统播放器播放 FLV 直播。
class VideoPlayerPlaybackEngine implements StreamPlaybackEngine {
  VideoPlayerController? _controller;
  FlvHlsRelay? _relay;
  StreamSubscription<String>? _relayErrors;
  final StreamController<PlaybackSnapshot> _snapshots =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  bool _disposed = false;

  /// 缓冲卡死看门狗：连续缓冲超过阈值时主动报错，交给上层自动切源或兜底。
  ///
  /// 注意：不能依赖 `value.position` 判断直播流是否卡死。直播 HLS 的 `duration`
  /// 为 0 或不定长（iOS 上甚至被换算成极小值），`video_player` 在每次轮询时会把
  /// `position` 钳制到 `duration`，导致直播流的 `position` 永远不推进，用它会
  /// 在 15 秒后把正常播放的线路误判为卡死并切走。这里改为只看 [VideoPlayerValue.isBuffering]：
  /// AVPlayer 自身通过 `playbackLikelyToKeepUp` 上报缓冲状态，持续缓冲才是真卡死。
  static const Duration _watchdogInterval = Duration(seconds: 3);
  static const int _stalledTickLimit = 5;
  Timer? _watchdog;
  int _stalledTicks = 0;

  /// 小于该阈值的时长视为直播的无效时长（iOS 直播流常为 0 / 负值 / 1ms 回绕值）。
  static const Duration _minMeaningfulDuration = Duration(seconds: 1);

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get snapshots => _snapshots.stream;

  @override
  Widget buildView() {
    final VideoPlayerController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Color(0xFF000000));
    }
    return VideoPlayer(controller);
  }

  @override
  Future<void> open(
    LiveStream stream, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await _releaseResources();
    if (_disposed) return;
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.opening));
    String playUrl = stream.url;
    Map<String, String> headers = _headersFor(stream);
    if (stream.kind == LiveStreamKind.flv) {
      try {
        final FlvHlsRelay relay = await FlvHlsRelay.start(
          stream,
          timeout: timeout,
        );
        if (_disposed) {
          await relay.stop();
          return;
        }
        _relay = relay;
        _relayErrors?.cancel();
        _relayErrors = relay.errors.listen((String message) {
          if (_disposed || _relay != relay || _controller == null) return;
          _emit(PlaybackSnapshot(phase: PlaybackPhase.error, error: message));
        });
        playUrl = relay.playlistUrl;
        headers = const <String, String>{};
      } on Object catch (failure) {
        _emit(
          PlaybackSnapshot(
            phase: PlaybackPhase.error,
            error: _errorText(failure),
          ),
        );
        rethrow;
      }
    }
    final VideoPlayerController controller = VideoPlayerController.networkUrl(
      Uri.parse(playUrl),
      httpHeaders: headers,
    );
    _controller = controller;
    controller.addListener(_onControllerChanged);
    try {
      await controller.initialize().timeout(timeout);
      if (_disposed || _controller != controller) {
        await controller.dispose();
        return;
      }
      await controller.play();
      _emit(_map(controller.value));
      _startWatchdog(controller);
    } on Object catch (failure) {
      if (_controller == controller) {
        _emit(
          PlaybackSnapshot(
            phase: PlaybackPhase.error,
            error: _errorText(failure),
          ),
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    await _releaseResources();
    _emit(const PlaybackSnapshot());
  }

  @override
  Future<void> play() async {
    await _controller?.play();
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
  }

  @override
  Future<void> setVolume(double volume) async {
    await _controller?.setVolume(volume.clamp(0, 1).toDouble());
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _releaseResources();
    await _snapshots.close();
  }

  Future<void> _releaseResources() async {
    _stopWatchdog();
    _relayErrors?.cancel();
    _relayErrors = null;
    final FlvHlsRelay? relay = _relay;
    _relay = null;
    if (relay != null) {
      try {
        await relay.stop();
      } on Object {
        // 释放中继异常不影响后续切源。
      }
    }
    await _releaseController();
  }

  static String _errorText(Object failure) {
    if (failure is StateError) {
      final String message = failure.message;
      if (message.trim().isNotEmpty) return message.trim();
    }
    if (failure is TimeoutException) return '线路加载超时，请换一条线路';
    if (failure is PlatformException) {
      final String message = (failure.message ?? '').trim();
      if (message.isNotEmpty) return message;
    }
    final String text = failure.toString().trim();
    if (text.isEmpty) return '线路加载失败';
    return text.length > 120 ? text.substring(0, 120) : text;
  }

  Future<void> _releaseController() async {
    final VideoPlayerController? controller = _controller;
    _controller = null;
    if (controller == null) return;
    controller.removeListener(_onControllerChanged);
    try {
      await controller.dispose();
    } on Object {
      // 释放异常不影响后续切源。
    }
  }

  void _onControllerChanged() {
    final VideoPlayerController? controller = _controller;
    if (_disposed || controller == null) return;
    _emit(_map(controller.value));
  }

  void _startWatchdog(VideoPlayerController controller) {
    _stopWatchdog();
    _stalledTicks = 0;
    _watchdog = Timer.periodic(_watchdogInterval, (Timer timer) {
      if (_disposed || _controller != controller) {
        timer.cancel();
        return;
      }
      final VideoPlayerValue value = controller.value;
      if (!value.isInitialized || value.hasError) return;
      // 非缓冲（含用户暂停、播放结束、正常播放）不视为卡死。
      if (!value.isBuffering) {
        _stalledTicks = 0;
        return;
      }
      _stalledTicks++;
      if (_stalledTicks >= _stalledTickLimit) {
        _stopWatchdog();
        _emit(
          const PlaybackSnapshot(
            phase: PlaybackPhase.error,
            error: '线路长时间缓冲无画面，已自动切换',
          ),
        );
      }
    });
  }

  void _stopWatchdog() {
    _watchdog?.cancel();
    _watchdog = null;
    _stalledTicks = 0;
  }

  PlaybackSnapshot _map(VideoPlayerValue value) {
    // 直播流的 duration 不可信（0 / 负值 / iOS 回绕的极小值），且 video_player 会把
    // position 钳制到 duration，这里统一归一为“时长 0、进度 0”，避免误判为 ended。
    final bool hasTimeline = value.duration >= _minMeaningfulDuration;
    final Duration duration = hasTimeline ? value.duration : Duration.zero;
    final Duration position = hasTimeline ? value.position : Duration.zero;
    final PlaybackPhase phase;
    String? error;
    if (value.hasError) {
      phase = PlaybackPhase.error;
      error = value.errorDescription ?? '播放失败';
    } else if (!value.isInitialized) {
      phase = PlaybackPhase.opening;
    } else if (value.isBuffering) {
      phase = PlaybackPhase.buffering;
    } else if (value.isPlaying) {
      phase = PlaybackPhase.playing;
    } else if (hasTimeline && position >= duration) {
      phase = PlaybackPhase.ended;
    } else {
      phase = PlaybackPhase.paused;
    }
    final double ratio = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;
    return PlaybackSnapshot(
      phase: phase,
      position: position,
      duration: duration,
      aspectRatio: ratio,
      volume: value.volume,
      error: error,
    );
  }

  Map<String, String> _headersFor(LiveStream stream) {
    final Uri? refererUri = stream.referer.isEmpty
        ? null
        : Uri.tryParse(stream.referer);
    return <String, String>{
      'User-Agent': kLiveUserAgent,
      ...stream.headers,
      if (stream.referer.isNotEmpty) 'Referer': stream.referer,
      if (refererUri != null && refererUri.host.isNotEmpty)
        'Origin': '${refererUri.scheme}://${refererUri.host}',
    };
  }

  void _emit(PlaybackSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    if (!_snapshots.isClosed) _snapshots.add(next);
  }
}
