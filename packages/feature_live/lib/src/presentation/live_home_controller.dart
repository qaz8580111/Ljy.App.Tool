import 'package:flutter/foundation.dart';

import '../domain/entities/live_match.dart';
import '../domain/entities/live_site.dart';
import '../domain/entities/live_source_option.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/repositories/live_source_options_repository.dart';
import '../domain/repositories/live_stream_repository.dart';
import '../utils/live_error.dart';
import '../utils/stream_url_utils.dart';

/// 直播首页控制器：直播源下拉（后台字典）→ 抓取场次 → 收藏球队筛选。
class LiveHomeController extends ChangeNotifier {
  LiveHomeController({
    required this._repository,
    required this._siteRepository,
    required this._sourceOptionsRepository,
  });

  final LiveStreamRepository _repository;
  final LiveSiteRepository _siteRepository;
  final LiveSourceOptionsRepository _sourceOptionsRepository;

  bool loading = false;
  String? error;
  String currentInput = '';
  Uri? currentSite;
  List<LiveMatch> matches = const <LiveMatch>[];
  List<LiveSite> sites = const <LiveSite>[];
  List<String> favoriteTeams = const <String>[];
  bool onlyFavorites = false;
  List<LiveSourceOption> sourceOptions = const <LiveSourceOption>[];
  bool optionsLoading = false;
  String? optionsError;
  LiveSourceOption? selectedOption;

  bool _disposed = false;

  List<LiveMatch> get visibleMatches {
    if (!onlyFavorites || favoriteTeams.isEmpty) return matches;
    final List<String> teams = favoriteTeams
        .map((String item) => item.toLowerCase())
        .toList(growable: false);
    return matches
        .where((LiveMatch match) {
          final String title = match.title.toLowerCase();
          return teams.any(title.contains);
        })
        .toList(growable: false);
  }

  /// 首次进入：读取历史与收藏，加载后台字典中的直播源下拉并自动抓取默认源。
  Future<void> init() async {
    sites = await _siteRepository.recentSites();
    favoriteTeams = await _siteRepository.favoriteTeams();
    if (_disposed) return;
    notifyListeners();
    await loadSourceOptions();
  }

  /// 加载直播源下拉选项；默认选中第一条并立即用其链接抓取。
  Future<void> loadSourceOptions() async {
    if (optionsLoading) return;
    optionsLoading = true;
    optionsError = null;
    notifyListeners();
    List<LiveSourceOption> options = const <LiveSourceOption>[];
    String? failure;
    try {
      options = await _sourceOptionsRepository.loadOptions();
    } on Object catch (error) {
      if (_disposed) return;
      failure = liveErrorText(error);
    }
    if (_disposed) return;
    sourceOptions = options;
    if (failure != null) {
      optionsError = failure;
    } else if (options.isEmpty) {
      optionsError = '暂无可用直播源，请先在后台字典中配置';
    }
    final LiveSourceOption? initial = options.isEmpty ? null : options.first;
    selectedOption = initial;
    optionsLoading = false;
    notifyListeners();
    if (initial != null && matches.isEmpty && !loading) {
      await fetch(initial.url);
    }
  }

  /// 用户在下拉中切换直播源：用该选项的链接重新抓取场次。
  Future<void> selectSource(LiveSourceOption option) async {
    if (loading) return;
    selectedOption = option;
    notifyListeners();
    await fetch(option.url);
  }

  Future<void> fetch(String input, {bool remember = true}) async {
    final Uri? uri = parseSiteInput(input);
    if (uri == null) {
      error = '请输入有效的聚合站地址';
      notifyListeners();
      return;
    }
    loading = true;
    error = null;
    currentInput = input.trim();
    currentSite = uri;
    notifyListeners();
    try {
      final List<LiveMatch> result = await _repository.fetchMatches(uri);
      if (_disposed) return;
      matches = result;
      if (result.isEmpty) {
        error = '没有识别到场次，可尝试直接粘贴某场比赛的详情页链接';
      }
      if (remember) {
        await _siteRepository.rememberSite(
          LiveSite(url: uri.toString(), name: uri.host),
        );
        sites = await _siteRepository.recentSites();
      }
    } on Object catch (failure) {
      if (_disposed) return;
      error = liveErrorText(failure);
      matches = const <LiveMatch>[];
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() async {
    final Uri? site = currentSite;
    if (site != null) {
      await fetch(site.toString(), remember: false);
    } else if (selectedOption != null) {
      await fetch(selectedOption!.url, remember: false);
    } else if (sites.isNotEmpty) {
      await fetch(sites.first.url, remember: false);
    }
  }

  void setOnlyFavorites(bool value) {
    if (onlyFavorites == value) return;
    onlyFavorites = value;
    notifyListeners();
  }

  Future<void> addFavoriteTeam(String team) async {
    final String keyword = team.trim();
    if (keyword.isEmpty || favoriteTeams.contains(keyword)) return;
    favoriteTeams = <String>[...favoriteTeams, keyword];
    notifyListeners();
    await _siteRepository.saveFavoriteTeams(favoriteTeams);
  }

  Future<void> removeFavoriteTeam(String team) async {
    if (!favoriteTeams.contains(team)) return;
    favoriteTeams = favoriteTeams
        .where((String item) => item != team)
        .toList(growable: false);
    if (favoriteTeams.isEmpty) onlyFavorites = false;
    notifyListeners();
    await _siteRepository.saveFavoriteTeams(favoriteTeams);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
