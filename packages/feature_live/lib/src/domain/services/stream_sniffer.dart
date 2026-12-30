import '../entities/live_stream.dart';

/// 通用嗅探器：加载任意页面并捕获真实媒体地址（含多级内嵌页面）。
///
/// 会话需要宿主页面把 WebView 挂载到组件树中，因此创建后由页面持有视图；
/// 嗅探结果通过 [StreamSniffSession.captured] 增量推送。
abstract interface class StreamSniffer {
  StreamSniffSession createSession(
    Uri pageUri, {
    Duration timeout = const Duration(seconds: 20),
    String? userAgent,
  });
}

abstract interface class StreamSniffSession {
  /// 增量产出的媒体线路。
  Stream<LiveStream> get captured;

  /// 嗅探结束（超时或提前收敛）时的完整结果。
  Future<List<LiveStream>> get done;

  /// 当前平台是否支持 WebView 嗅探（Web 端为 false）。
  bool get isSupported;

  /// 提前结束嗅探。
  Future<void> stop();

  Future<void> dispose();
}
