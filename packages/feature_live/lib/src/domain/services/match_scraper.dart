import '../entities/live_match.dart';
import '../entities/live_stream.dart';

/// 站点适配器契约：已知站点可走 HTTP 快速解析；未知站点由通用抓取器兜底。
abstract interface class MatchScraper {
  bool supports(Uri siteUri);

  Future<List<LiveMatch>> fetchMatches(Uri siteUri);

  Future<List<LiveStream>> fetchStreams(LiveMatch match);
}
