import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/reader_book.dart';
import 'models/reader_config.dart';
import 'models/reader_progress.dart';
import 'reader_json.dart';

/// 阅读业务的本地持久化：配置、进度、本地书架、隐藏列表与搜索历史。
class ReaderStorage {
  ReaderStorage._(this._prefs);

  static const String _configKey = 'reader.v1.config';
  static const String _progressKey = 'reader.v1.progress';
  static const String _openedKey = 'reader.v1.opened';
  static const String _shelfKey = 'reader.v1.shelf_cache';
  static const String _hiddenKey = 'reader.v1.hidden';
  static const String _historyKey = 'reader.v1.search_history';
  static const String _chapterTitlesPrefix = 'reader.v1.chapter_titles.';
  static const int searchHistoryLimit = 10;

  static Future<ReaderStorage> create() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return ReaderStorage._(prefs);
  }

  final SharedPreferences _prefs;

  ReaderConfig readConfig() {
    final Map<String, dynamic>? json = _decodeMap(_prefs.getString(_configKey));
    return json == null ? const ReaderConfig() : ReaderConfig.fromJson(json);
  }

  Future<void> writeConfig(ReaderConfig config) async {
    await _prefs.setString(_configKey, jsonEncode(config.toJson()));
  }

  Map<String, ReaderProgress> readProgressMap() {
    final Map<String, dynamic>? json = _decodeMap(
      _prefs.getString(_progressKey),
    );
    if (json == null) return <String, ReaderProgress>{};
    final Map<String, ReaderProgress> result = <String, ReaderProgress>{};
    json.forEach((String bookId, Object? value) {
      final Map<String, dynamic>? map = readerAsMap(value);
      if (map != null) {
        result[bookId] = ReaderProgress.fromJson(map);
      }
    });
    return result;
  }

  ReaderProgress? readProgress(String bookId) => readProgressMap()[bookId];

  Future<void> writeProgress(String bookId, ReaderProgress progress) async {
    final Map<String, dynamic> json = <String, dynamic>{};
    readProgressMap().forEach((String key, ReaderProgress value) {
      json[key] = value.toJson();
    });
    json[bookId] = progress.toJson();
    await _prefs.setString(_progressKey, jsonEncode(json));
  }

  Map<String, ReaderShelfBook> readOpenedMap() {
    final Map<String, dynamic>? json = _decodeMap(_prefs.getString(_openedKey));
    if (json == null) return <String, ReaderShelfBook>{};
    final Map<String, ReaderShelfBook> result = <String, ReaderShelfBook>{};
    json.forEach((String bookId, Object? value) {
      final Map<String, dynamic>? map = readerAsMap(value);
      if (map != null) {
        result[bookId] = ReaderShelfBook.fromJson(map);
      }
    });
    return result;
  }

  List<ReaderShelfBook> readOpenedBooks() =>
      readOpenedMap().values.toList(growable: false);

  Future<void> saveOpenedBook(ReaderShelfBook book) async {
    final Map<String, dynamic> json = <String, dynamic>{};
    readOpenedMap().forEach((String key, ReaderShelfBook value) {
      json[key] = value.toJson();
    });
    json[book.bookId] = book.toJson();
    await _prefs.setString(_openedKey, jsonEncode(json));
  }

  bool get hasShelfCache => _prefs.containsKey(_shelfKey);

  List<ReaderShelfBook> readShelfCache() {
    return readerAsMapList(_decode(_prefs.getString(_shelfKey)))
        .map(ReaderShelfBook.fromJson)
        .where((ReaderShelfBook book) => book.bookId.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> writeShelfCache(List<ReaderShelfBook> books) async {
    await _prefs.setString(
      _shelfKey,
      jsonEncode(books.map((ReaderShelfBook book) => book.toJson()).toList()),
    );
  }

  Set<String> readHiddenBookIds() {
    return (_prefs.getStringList(_hiddenKey) ?? const <String>[]).toSet();
  }

  Future<void> hideBooks(Iterable<String> bookIds) async {
    final Set<String> hidden = readHiddenBookIds()..addAll(bookIds);
    await _prefs.setStringList(_hiddenKey, hidden.toList(growable: false));
  }

  Future<void> unhideBook(String bookId) => unhideBooks(<String>[bookId]);

  Future<void> unhideBooks(Iterable<String> bookIds) async {
    final Set<String> hidden = readHiddenBookIds()..removeAll(bookIds);
    await _prefs.setStringList(_hiddenKey, hidden.toList(growable: false));
  }

  List<String> readSearchHistory() =>
      _prefs.getStringList(_historyKey) ?? const <String>[];

  Future<List<String>> addSearchHistory(String keyword) async {
    final String value = keyword.trim();
    final List<String> history = List<String>.of(readSearchHistory())
      ..remove(value);
    if (value.isNotEmpty) {
      history.insert(0, value);
    }
    if (history.length > searchHistoryLimit) {
      history.removeRange(searchHistoryLimit, history.length);
    }
    await _prefs.setStringList(_historyKey, history);
    return history;
  }

  Future<void> clearSearchHistory() async {
    await _prefs.remove(_historyKey);
  }

  // ------------------------------------------------------- 章节标题缓存

  /// 章节标题缓存：`{章节 Url: 章节标题}`。
  ///
  /// 服务端书架只回传 `ReadChapter`（章节 Url），没有章节标题，
  /// 需要借助目录缓存把 Url 还原成书架上可展示的章节名。
  Map<String, String> readChapterTitles(String bookId) {
    final Map<String, dynamic>? json = _decodeMap(
      _prefs.getString('$_chapterTitlesPrefix$bookId'),
    );
    if (json == null) return <String, String>{};
    final Map<String, String> result = <String, String>{};
    json.forEach((String url, Object? value) {
      if (value is String && value.isNotEmpty) result[url] = value;
    });
    return result;
  }

  String? readChapterTitle(String bookId, String chapterUrl) =>
      readChapterTitles(bookId)[chapterUrl];

  Future<void> saveChapterTitles(
    String bookId,
    Map<String, String> titles,
  ) async {
    if (titles.isEmpty) return;
    await _prefs.setString('$_chapterTitlesPrefix$bookId', jsonEncode(titles));
  }

  Future<void> saveChapterTitle(
    String bookId,
    String chapterUrl,
    String chapterName,
  ) async {
    if (chapterUrl.isEmpty || chapterName.isEmpty) return;
    final Map<String, String> titles = readChapterTitles(bookId);
    if (titles[chapterUrl] == chapterName) return;
    titles[chapterUrl] = chapterName;
    await saveChapterTitles(bookId, titles);
  }

  Object? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Map<String, dynamic>? _decodeMap(String? raw) => readerAsMap(_decode(raw));
}
