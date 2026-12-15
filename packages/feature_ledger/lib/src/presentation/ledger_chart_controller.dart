import 'package:flutter/foundation.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_book_store.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_error.dart';
import '../utils/ledger_period.dart';

/// 统计图表状态：时间范围、收支类型、顶部汇总、柱状图与分类排行。
class LedgerChartController extends ChangeNotifier {
  LedgerChartController({
    required this.repository,
    required this.books,
    this.token,
  }) {
    books.addListener(_onBooksChanged);
  }

  final LedgerRepository repository;
  final LedgerBookStore books;
  final String? token;

  LedgerTimeRange range = LedgerTimeRange.month;
  LedgerPeriod period = ledgerPeriodOf(LedgerTimeRange.month);
  bool isExpense = true;

  LedgerChartStatistics statistics = LedgerChartStatistics.empty;
  List<LedgerChartBar> bars = const <LedgerChartBar>[];
  String? selectedKey;

  bool loading = false;
  bool refreshing = false;
  String? error;

  bool _loaded = false;
  String _lastLedger = '';
  bool _disposed = false;

  String get typeName => isExpense ? LedgerType.expense : LedgerType.income;

  bool get loaded => _loaded;

  List<LedgerCategoryShare> get shares => statistics.sharesOf(isExpense);

  Future<void> reload() async {
    if (books.current.isEmpty) {
      await books.ensureLoaded(token: token);
      if (_disposed) return;
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (loading || refreshing) return;
    final String ledger = books.current;
    if (ledger.isEmpty) {
      error = books.error ?? '账本加载失败';
      _notify();
      return;
    }
    _lastLedger = ledger;
    loading = !_loaded;
    refreshing = _loaded;
    error = null;
    _notify();

    try {
      final List<Object> result = await Future.wait<Object>(<Future<Object>>[
        repository.fetchChartStatistics(
          ledger: ledger,
          sdate: period.sdate,
          edate: period.edate,
          type: typeName,
          token: token,
        ),
        if (range == LedgerTimeRange.total)
          Future<List<LedgerChartBar>>.value(const <LedgerChartBar>[])
        else
          repository.fetchChartBars(
            ledger: ledger,
            queryType: range.queryType,
            type: typeName,
            token: token,
          ),
      ]);
      statistics = result[0] as LedgerChartStatistics;
      bars = result[1] as List<LedgerChartBar>;
      _loaded = true;
    } on Object catch (exception) {
      error = ledgerErrorText(exception);
    } finally {
      loading = false;
      refreshing = false;
      _notify();
    }
  }

  Future<void> selectRange(LedgerTimeRange next) async {
    if (next == range) return;
    range = next;
    period = ledgerPeriodOf(next);
    selectedKey = null;
    _notify();
    await refresh();
  }

  Future<void> selectType(bool expense) async {
    if (expense == isExpense) return;
    isExpense = expense;
    selectedKey = null;
    _notify();
    await refresh();
  }

  /// 点击柱子：按柱子的时间点反算区间，仅重拉顶部统计与排行。
  Future<void> selectBar(LedgerChartBar bar) async {
    selectedKey = bar.key;
    final LedgerPeriod? next = ledgerPeriodFromKey(range, bar.key);
    _notify();
    if (next == null) return;

    period = next;
    if (loading || refreshing) return;
    refreshing = true;
    _notify();
    try {
      statistics = await repository.fetchChartStatistics(
        ledger: books.current,
        sdate: period.sdate,
        edate: period.edate,
        type: typeName,
        token: token,
      );
      error = null;
    } on Object catch (exception) {
      error = ledgerErrorText(exception);
    } finally {
      refreshing = false;
      _notify();
    }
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
