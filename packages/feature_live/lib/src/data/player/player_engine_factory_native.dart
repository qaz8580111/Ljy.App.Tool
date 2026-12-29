import '../../domain/services/stream_playback_engine.dart';
import 'video_player_engine.dart';

/// 原生端（iOS / Android）：video_player（AVPlayer / ExoPlayer）。
StreamPlaybackEngine createPlaybackEngine() => VideoPlayerPlaybackEngine();
