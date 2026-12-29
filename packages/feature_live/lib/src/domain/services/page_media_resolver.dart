import '../entities/live_stream.dart';

/// 网页播放页解析器：把「网页型线路」转换为可直接交给播放内核的媒体地址。
///
/// 原生端由 WebView 嗅探（[StreamSniffer]）完成；Web 预览由本地开发代理的
/// 无头浏览器能力完成。解析失败时返回空列表，调用方保留网页线路兜底。
abstract interface class PageMediaResolver {
  /// 当前平台是否具备网页播放页解析能力。
  bool get isSupported;

  /// 解析单条网页线路；失败返回空列表，不应抛错。
  Future<List<LiveStream>> resolve(LiveStream page);
}
