import 'package:flutter/foundation.dart';

import '../data/ledger_storage.dart';
import '../data/models/ledger_models.dart';
import '../utils/ledger_error.dart';
import 'ledger_repository.dart';

/// 当前账本状态：首页、记账页、图表页共享，保证三处始终指向同一账本。
///
/// 账本保存在本地 [LedgerStorage]，卸载重进仍保留上次选择。
class LedgerBookStore extends ChangeNotifier {
  LedgerBookStore({required this.repository, required this.storage});

  final LedgerRepository repository;
  final LedgerStorage storage;

  List<LedgerBook> _books = const <LedgerBook>[];
  String _current = '';
  bool _loaded = false;
  bool _loading = false;
  String? _error;

  List<LedgerBook> get books => _books;
  String get current => _current;
  bool get loaded => _loaded;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasBooks => _books.isNotEmpty;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// 首次进入拉取账本；已加载则直接复用，[force] 用于下拉刷新。
  Future<void> ensureLoaded({String? token, bool force = false}) async {
    if (_loading) return;
    if (_loaded && !force) return;

    _loading = true;
    _error = null;
    _notify();
    try {
      final List<LedgerBook> books = await repository.fetchBooks(token: token);
      final String? saved = await storage.readLedger();
      _books = books;
      // 优先本地记忆，其次首个账本；服务端账本被删时自动回落。
      final bool savedExists =
          saved != null && books.any((LedgerBook book) => book.name == saved);
      _current = savedExists
          ? saved
          : (books.isNotEmpty ? books.first.name : '');
      if (_current.isNotEmpty && _current != saved) {
        await storage.writeLedger(_current);
      }
      _loaded = true;
    } on Object catch (error) {
      _error = ledgerErrorText(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// 手动切换账本：立即写本地并通知所有页面。
  Future<void> select(String name) async {
    final String next = name.trim();
    if (next.isEmpty || next == _current) return;
    _current = next;
    _notify();
    await storage.writeLedger(next);
  }

  /// 记账页允许「本单临时换账本」，不改变首页当前账本，因此单独写库。
  Future<void> remember(String name) async {
    final String next = name.trim();
    if (next.isEmpty) return;
    await storage.writeLedger(next);
  }
}
