import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/reader_book.dart';
import '../../data/reader_exceptions.dart';
import '../../domain/reader_repository.dart';

/// 搜索页状态：关键词、历史记录与结果列表。
class ReaderSearchController extends ChangeNotifier {
  ReaderSearchController({
    required this.repository,
    required this.auth,
  }) {
    history = repository.readSearchHistory();
  }

  final ReaderRepository repository;
  final AuthService auth;

  List<String> history = const <String>[];
  List<ReaderSearchBook> results = const <ReaderSearchBook>[];
  bool loading = false;
  bool adding = false;
  bool searched = false;
  String keyword = '';
  String? error;

  bool get isLoggedIn => auth.isLoggedIn;

  bool get hasHistory => history.isNotEmpty;

  Future<void> search(String value) async {
    final String trimmed = value.trim();
    keyword = trimmed;
    error = null;

    if (trimmed.isEmpty) {
      results = const <ReaderSearchBook>[];
      searched = false;
      notifyListeners();
      return;
    }

    final String? token = auth.userId;
    if (token == null) {
      searched = true;
      results = const <ReaderSearchBook>[];
      error = '请先登录后再搜索';
      notifyListeners();
      return;
    }

    loading = true;
    searched = true;
    notifyListeners();

    try {
      results = await repository.searchBooks(token: token, keyword: trimmed);
      history = repository.readSearchHistory();
    } on ReaderException catch (exception) {
      results = const <ReaderSearchBook>[];
      error = exception.message;
    } catch (exception) {
      results = const <ReaderSearchBook>[];
      error = '搜索失败：$exception';
    }

    loading = false;
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await repository.clearSearchHistory();
    history = const <String>[];
    notifyListeners();
  }

  /// 加入书架。成功返回 null，失败返回可直接展示的错误文案。
  Future<String?> addToShelf(ReaderSearchBook book) async {
    if (adding) return '正在添加，请稍候';
    final String? token = auth.userId;
    if (token == null) return '请先登录后再添加';
    adding = true;
    notifyListeners();
    try {
      await repository.addBookToShelf(token: token, book: book);
      return null;
    } on ReaderException catch (exception) {
      return exception.message;
    } catch (_) {
      return '加入书架失败，请稍后重试';
    } finally {
      adding = false;
      notifyListeners();
    }
  }
}
