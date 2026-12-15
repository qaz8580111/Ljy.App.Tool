import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「最近使用」：按打开顺序倒序记录首页入口，最多保留 [maxCount] 个。
///
/// 只影响首页展示，与路由表无关：所有应用仍然是从首页 push 的独立全屏页面。
class RecentAppsService extends ChangeNotifier {
  RecentAppsService._(this._prefs, List<String> ids) : _ids = ids;

  static const String _prefsKey = 'host.recent_apps.ids';

  /// 首页最多展示的最近使用数量（两行四列）。
  static const int maxCount = 8;

  final SharedPreferences _prefs;
  final List<String> _ids;

  /// 读取本地记录，剔除已下线模块与重复 id，避免历史数据污染宫格。
  static Future<RecentAppsService> create({
    required Set<String> availableIds,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> stored =
        prefs.getStringList(_prefsKey) ?? const <String>[];
    final List<String> ids = <String>[];
    for (final String id in stored) {
      if (ids.length >= maxCount) break;
      if (availableIds.contains(id) && !ids.contains(id)) {
        ids.add(id);
      }
    }
    return RecentAppsService._(prefs, ids);
  }

  /// 最近使用顺序，索引 0 为最近一次打开。
  List<String> get ids => UnmodifiableListView<String>(_ids);

  /// 记录一次打开：已存在则提到最前，超出上限淘汰最久未用的。
  Future<void> record(String id) async {
    if (id.isEmpty) return;
    final int index = _ids.indexOf(id);
    if (index == 0) return;
    if (index > 0) {
      _ids.removeAt(index);
    }
    _ids.insert(0, id);
    if (_ids.length > maxCount) {
      _ids.removeRange(maxCount, _ids.length);
    }
    await _persist();
  }

  Future<void> _persist() async {
    await _prefs.setStringList(_prefsKey, _ids);
    notifyListeners();
  }
}
