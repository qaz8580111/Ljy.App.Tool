import '../../domain/services/stream_playback_engine.dart';
import 'web_player_engine.dart';

/// Web 预览：`<video>` + hls.js / mpegts.js，支持 m3u8 与 FLV 直播流。
StreamPlaybackEngine createPlaybackEngine() => WebPlaybackEngine();
