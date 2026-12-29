import '../entities/live_site.dart';

/// 本地记忆：最近使用的站点、收藏球队关键词、每场次上次可用的线路。
abstract interface class LiveSiteRepository {
  Future<List<LiveSite>> recentSites();

  Future<void> rememberSite(LiveSite site);

  Future<List<String>> favoriteTeams();

  Future<void> saveFavoriteTeams(List<String> teams);

  Future<String?> lastGoodUrl(String matchKey);

  Future<void> rememberGoodStream(String matchKey, String url);
}
