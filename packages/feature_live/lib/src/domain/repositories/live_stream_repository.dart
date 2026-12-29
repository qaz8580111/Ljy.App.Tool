import '../entities/live_match.dart';
import '../entities/live_stream.dart';

/// 场次与线路的统一编排入口：抓取、合并、去重、探活、排序。
abstract interface class LiveStreamRepository {
  /// 抓取站点页面上可选的场次列表。
  Future<List<LiveMatch>> fetchMatches(Uri siteUri);

  /// 解析并探活某场次的全部线路（静态解析，不含 WebView 嗅探）。
  Future<List<LiveStream>> fetchStreams(LiveMatch match);

  /// 合并多来源候选线路：去重、排序、并发探活，并优先展示上次可用线路。
  Future<List<LiveStream>> mergeStreams(
    Iterable<LiveStream> incoming, {
    Iterable<LiveStream> existing = const <LiveStream>[],
    String matchKey = '',
  });
}
