import 'package:flutter/foundation.dart';

/// 播放状态机阶段：idle → opening → buffering → playing ⇄ paused，异常进入 error。
enum PlaybackPhase { idle, opening, buffering, playing, paused, ended, error }

/// 播放内核向上暴露的统一快照，页面只依赖它渲染，不感知具体播放器实现。
@immutable
class PlaybackSnapshot {
  const PlaybackSnapshot({
    this.phase = PlaybackPhase.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.aspectRatio = 16 / 9,
    this.volume = 1,
    this.error,
  });

  final PlaybackPhase phase;
  final Duration position;
  final Duration duration;
  final double aspectRatio;
  final double volume;
  final String? error;

  bool get isPlaying => phase == PlaybackPhase.playing;

  bool get isBusy =>
      phase == PlaybackPhase.opening || phase == PlaybackPhase.buffering;

  bool get isError => phase == PlaybackPhase.error;

  /// 直播流通常没有总时长。
  bool get isLive => duration <= Duration.zero;

  PlaybackSnapshot copyWith({
    PlaybackPhase? phase,
    Duration? position,
    Duration? duration,
    double? aspectRatio,
    double? volume,
    String? error,
    bool clearError = false,
  }) {
    return PlaybackSnapshot(
      phase: phase ?? this.phase,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      volume: volume ?? this.volume,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
