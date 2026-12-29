import '../../domain/entities/live_match.dart';
import '../../domain/entities/live_stream.dart';

/// 模块内页面间的内存态传递：路由只带必要参数，场次与线路列表放这里。
class LiveSessionStore {
  LiveMatch? match;
  List<LiveStream> streams = const <LiveStream>[];
  LiveStream? selected;
  List<LiveStream> captured = const <LiveStream>[];

  void setMatch(LiveMatch value) {
    if (match?.key != value.key) {
      streams = const <LiveStream>[];
      selected = null;
      captured = const <LiveStream>[];
    }
    match = value;
  }

  void setStreams(List<LiveStream> value) {
    streams = List<LiveStream>.unmodifiable(value);
  }

  void setSelected(LiveStream? value) {
    selected = value;
  }

  void setCaptured(List<LiveStream> value) {
    captured = List<LiveStream>.unmodifiable(value);
  }

  /// 取走手动捕获的线路并清空，避免重复合并。
  List<LiveStream> takeCaptured() {
    final List<LiveStream> value = captured;
    captured = const <LiveStream>[];
    return value;
  }

  void clear() {
    match = null;
    streams = const <LiveStream>[];
    selected = null;
    captured = const <LiveStream>[];
  }
}
