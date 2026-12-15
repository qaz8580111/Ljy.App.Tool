import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/reader_chapter.dart';
import 'reader_json.dart';

/// 章节正文 LRU 缓存：最近阅读的少量章节落盘，减少重复请求。
class ReaderChapterCache {
  ReaderChapterCache._(this._prefs) {
    _order.addAll(_prefs.getStringList(_orderKey) ?? const <String>[]);
  }

  static const int maxEntries = 20;
  static const String _keyPrefix = 'reader.v1.chapter.';
  static const String _orderKey = 'reader.v1.chapter_order';

  static Future<ReaderChapterCache> create() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return ReaderChapterCache._(prefs);
  }

  final SharedPreferences _prefs;
  final List<String> _order = <String>[];

  static String _entryId(String bookId, int chapterIndex) =>
      '$bookId#$chapterIndex';

  static String _storageKey(String bookId, int chapterIndex) =>
      '$_keyPrefix$bookId.$chapterIndex';

  ReaderChapterContent? read(String bookId, int chapterIndex) {
    final String? raw = _prefs.getString(_storageKey(bookId, chapterIndex));
    final Map<String, dynamic>? json = readerAsMap(_decode(raw));
    if (json == null) return null;
    _touch(_entryId(bookId, chapterIndex));
    return ReaderChapterContent.fromJson(json);
  }

  Future<void> write(ReaderChapterContent content) async {
    final String entryId = _entryId(content.bookId, content.chapterIndex);
    await _prefs.setString(
      _storageKey(content.bookId, content.chapterIndex),
      jsonEncode(content.toJson()),
    );
    _order.remove(entryId);
    _order.add(entryId);
    while (_order.length > maxEntries) {
      final String removed = _order.removeAt(0);
      final int split = removed.lastIndexOf('#');
      if (split <= 0) continue;
      final String bookId = removed.substring(0, split);
      final String index = removed.substring(split + 1);
      await _prefs.remove(_storageKey(bookId, int.tryParse(index) ?? 0));
    }
    await _prefs.setStringList(_orderKey, _order);
  }

  Future<void> clear() async {
    for (final String entryId in _order) {
      final int split = entryId.lastIndexOf('#');
      if (split <= 0) continue;
      final String bookId = entryId.substring(0, split);
      final String index = entryId.substring(split + 1);
      await _prefs.remove(_storageKey(bookId, int.tryParse(index) ?? 0));
    }
    _order.clear();
    await _prefs.remove(_orderKey);
  }

  void _touch(String entryId) {
    if (_order.isEmpty || _order.last != entryId) {
      _order.remove(entryId);
      _order.add(entryId);
      unawaited(_prefs.setStringList(_orderKey, _order));
    }
  }

  Object? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
