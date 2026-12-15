import 'package:flutter/foundation.dart';

import '../data/models/blog_models.dart';
import '../domain/blog_repository.dart';
import '../utils/blog_error.dart';

/// 列表页状态：分页加载、标题搜索、删除。
class BlogListController extends ChangeNotifier {
  BlogListController({
    required this.repository,
    required this.kind,
    required this.token,
    this.pageSize = 10,
  });

  final BlogRepository repository;
  final BlogModuleKind kind;
  final String? token;
  final int pageSize;

  final List<BlogListItem> _items = <BlogListItem>[];
  List<BlogListItem> get items => List<BlogListItem>.unmodifiable(_items);

  bool _loading = false;
  bool _loadingMore = false;
  bool _loaded = false;
  String? _error;
  String _keyword = '';
  int _pageIndex = 0;
  int _total = 0;

  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get loaded => _loaded;
  String? get error => _error;
  String get keyword => _keyword;
  bool get hasMore => _loaded && _items.length < _total;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// 首次进入 / 下拉刷新 / 搜索：重置到第一页。
  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _notify();
    try {
      final BlogPaged page = await repository.fetchPage(
        kind,
        pageIndex: 1,
        pageSize: pageSize,
        title: _keyword,
      );
      _items
        ..clear()
        ..addAll(page.rows);
      _pageIndex = 1;
      _total = _resolveTotal(page, page.rows.length);
      _loaded = true;
    } on Object catch (error) {
      _error = blogErrorText(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// 触底加载下一页；返回非空字符串表示需要提示的错误。
  Future<String?> loadMore() async {
    if (_loading || _loadingMore || !hasMore) return null;
    _loadingMore = true;
    _notify();
    String? message;
    try {
      final int next = _pageIndex + 1;
      final BlogPaged page = await repository.fetchPage(
        kind,
        pageIndex: next,
        pageSize: pageSize,
        title: _keyword,
      );
      _pageIndex = next;
      _items.addAll(page.rows);
      _total = _resolveTotal(page, _items.length);
    } on Object catch (error) {
      message = blogErrorText(error);
    } finally {
      _loadingMore = false;
      _notify();
    }
    return message;
  }

  /// 按标题搜索；空字符串代表清空搜索。
  Future<void> search(String keyword) {
    final String next = keyword.trim();
    if (next == _keyword) return refresh();
    _keyword = next;
    return refresh();
  }

  /// 删除成功后同步本地列表；返回可直接展示的提示文案。
  Future<String> remove(BlogListItem item) async {
    try {
      await repository.deleteEntry(kind, item.id, token: token);
      _items.removeWhere((BlogListItem element) => element.id == item.id);
      if (_total > 0) _total -= 1;
      _notify();
      return '已删除「${item.title}」';
    } on Object catch (error) {
      return blogErrorText(error);
    }
  }

  int _resolveTotal(BlogPaged page, int loadedCount) {
    if (page.total > 0) return page.total;
    // 服务端未返回总数时，用「本页是否满页」推断是否还有下一页。
    final bool lastPage =
        page.rows.length < pageSize || page.rows.isEmpty;
    return lastPage ? loadedCount : loadedCount + 1;
  }
}
