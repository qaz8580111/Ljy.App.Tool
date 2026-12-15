import 'package:flutter/foundation.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_book_store.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_date_utils.dart';
import '../utils/ledger_error.dart';

/// 账单首页状态：月收支汇总 + 按日分组的记录列表（分页加载、左滑删除）。
class LedgerHomeController extends ChangeNotifier {
  LedgerHomeController({
    required this.repository,
    required this.books,
    this.token,
  }) {
    books.addListener(_onBooksChanged);
  }

  final LedgerRepository repository;
  final LedgerBookStore books;
  final String? token;

  /// 首页汇总固定取当前自然月（`yyyy-MM`）。
  final String yearMonth = ledgerFormatMonth(DateTime.now());

  LedgerMonthSummary month = LedgerMonthSummary.empty;
  List<LedgerDayGroup> groups = const <LedgerDayGroup>[];

  bool loading = false;
  bool refreshing = false;
  bool loadingMore = false;
  bool hasMore = true;

  /// 仅在首屏无数据时展示整页错误，之后的失败交给 Toast。
  String? error;

  /// 当前左滑展开的记录，`null` 表示全部收起。
  int? swipedId;

  int _page = 1;
  String _lastLedger = '';
  bool _disposed = false;

  bool get isEmpty => groups.isEmpty;

  /// 首次进入：先确保账本可用，再拉首屏数据。
  Future<void> reload() async {
    if (books.current.isEmpty) {
      await books.ensureLoaded(token: token);
      if (_disposed) return;
    }
    await refresh();
  }

  /// 下拉刷新 / 重新加载首屏。
  Future<void> refresh() async {
    if (loading || refreshing) return;
    final String ledger = books.current;
    if (ledger.isEmpty) {
      error = books.error;
      _notify();
      return;
    }
    _lastLedger = ledger;

    final bool first = groups.isEmpty;
    loading = first;
    refreshing = !first;
    error = null;
    _notify();

    try {
      final List<Object> result = await Future.wait<Object>(<Future<Object>>[
        repository.fetchMonthSummary(ledger, yearMonth, token: token),
        repository.fetchRecords(ledger, 1, token: token),
      ]);
      month = result[0] as LedgerMonthSummary;
      groups = result[1] as List<LedgerDayGroup>;
      _page = 1;
      hasMore = groups.isNotEmpty;
    } on Object catch (exception) {
      error = ledgerErrorText(exception);
      hasMore = false;
    } finally {
      loading = false;
      refreshing = false;
      _notify();
    }
  }

  /// 上拉加载下一页；返回非空字符串表示失败，由页面 Toast 提示。
  Future<String?> loadMore() async {
    if (loading || refreshing || loadingMore || !hasMore) return null;
    final String ledger = books.current;
    if (ledger.isEmpty) return null;

    loadingMore = true;
    _notify();
    try {
      final List<LedgerDayGroup> next = await repository.fetchRecords(
        ledger,
        _page + 1,
        token: token,
      );
      if (next.isEmpty) {
        hasMore = false;
      } else {
        groups = <LedgerDayGroup>[...groups, ...next];
        _page += 1;
        hasMore = true;
      }
      return null;
    } on Object catch (exception) {
      hasMore = false;
      return ledgerErrorText(exception);
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  /// 删除记录：成功后静默刷新首页；返回非空字符串表示失败。
  Future<String?> deleteRecord(int id) async {
    try {
      await repository.deleteRecord(id, token: token);
      swipedId = null;
      _notify();
      await refresh();
      return null;
    } on Object catch (exception) {
      return ledgerErrorText(exception);
    }
  }

  void toggleSwipe(int id) {
    swipedId = swipedId == id ? null : id;
    _notify();
  }

  void closeSwipe() {
    if (swipedId == null) return;
    swipedId = null;
    _notify();
  }

  void _onBooksChanged() {
    if (_disposed) return;
    final String current = books.current;
    if (current.isEmpty || current == _lastLedger) return;
    refresh();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    books.removeListener(_onBooksChanged);
    super.dispose();
  }
}
