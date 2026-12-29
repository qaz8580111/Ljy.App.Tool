import 'package:flutter/widgets.dart';

import '../entities/live_stream.dart';
import '../entities/playback_state.dart';

/// 播放内核契约：屏蔽 video_player / 未来 media_kit 的差异。
abstract interface class StreamPlaybackEngine {
  PlaybackSnapshot get snapshot;

  Stream<PlaybackSnapshot> get snapshots;

  /// 播放画面；未就绪时返回占位组件。
  Widget buildView();

  /// 打开并开始播放；[timeout] 为首帧超时，超时视为失败。
  Future<void> open(LiveStream stream, {Duration timeout});

  /// 关闭当前播放并释放底层资源（切到网页型线路时调用）。
  Future<void> close();

  Future<void> play();

  Future<void> pause();

  Future<void> setVolume(double volume);

  Future<void> dispose();
}
