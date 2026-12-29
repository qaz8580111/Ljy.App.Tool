import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/live_site.dart';
import '../../domain/repositories/live_site_repository.dart';

/// 本地记忆实现：全部数据留在本机，不上传任何站点或线路信息。
class LiveLocalStore implements LiveSiteRepository {
  static const String _sitesKey = 'live.recent_sites';
  static const String _teamsKey = 'live.favorite_teams';
  static const String _lastGoodKey = 'live.last_good_streams';
  static const int _maxSites = 10;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<List<LiveSite>> recentSites() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_sitesKey);
    if (raw == null || raw.isEmpty) return const <LiveSite>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <LiveSite>[];
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map(
            (Map<Object?, Object?> item) =>
                LiveSite.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((LiveSite site) => site.url.isNotEmpty)
          .toList(growable: false);
    } on Object {
      return const <LiveSite>[];
    }
  }

  @override
  Future<void> rememberSite(LiveSite site) async {
    if (site.url.isEmpty) return;
    final List<LiveSite> sites = await recentSites();
    final List<LiveSite> next = <LiveSite>[
      site,
      ...sites.where((LiveSite item) => item.url != site.url),
    ];
    if (next.length > _maxSites) next.removeRange(_maxSites, next.length);
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(
      _sitesKey,
      jsonEncode(next.map((LiveSite item) => item.toJson()).toList()),
    );
  }

  @override
  Future<List<String>> favoriteTeams() async {
    final SharedPreferences prefs = await _prefs;
    return prefs.getStringList(_teamsKey) ?? const <String>[];
  }

  @override
  Future<void> saveFavoriteTeams(List<String> teams) async {
    final List<String> cleaned = teams
        .map((String item) => item.trim())
        .where((String item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final SharedPreferences prefs = await _prefs;
    await prefs.setStringList(_teamsKey, cleaned);
  }

  Future<Map<String, String>> _lastGoodMap(SharedPreferences prefs) async {
    final String? raw = prefs.getString(_lastGoodKey);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return decoded.map(
        (Object? key, Object? value) =>
            MapEntry<String, String>(key.toString(), value.toString()),
      );
    } on Object {
      return <String, String>{};
    }
  }

  @override
  Future<String?> lastGoodUrl(String matchKey) async {
    if (matchKey.isEmpty) return null;
    final SharedPreferences prefs = await _prefs;
    final Map<String, String> map = await _lastGoodMap(prefs);
    return map[matchKey];
  }

  @override
  Future<void> rememberGoodStream(String matchKey, String url) async {
    if (matchKey.isEmpty || url.isEmpty) return;
    final SharedPreferences prefs = await _prefs;
    final Map<String, String> map = await _lastGoodMap(prefs);
    map[matchKey] = url;
    // 只保留最近 60 条场次记录，避免无限增长。
    if (map.length > 60) {
      final List<String> keys = map.keys.toList()..removeRange(0, map.length - 60);
      for (final String key in keys) {
        map.remove(key);
      }
    }
    await prefs.setString(_lastGoodKey, jsonEncode(map));
  }
}
