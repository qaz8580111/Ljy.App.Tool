import 'dart:async';

import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/reader_book.dart';
import '../../data/reader_exceptions.dart';
import '../../domain/reader_repository.dart';

enum ReaderShelfStatus { initial, loading, ready, error }

/// 书架页状态：合并“服务端书架 + 本地阅读记录 − 本地隐藏”。
class ReaderBookshelfController extends ChangeNotifier {
  ReaderBookshelfController({
    required this.repository,
    required this.auth,
  }) {
    _subscription = auth.changes.listen((String? _) => load());
  }

  final ReaderRepository repository;
  final AuthService auth;
  StreamSubscription<String?>? _subscription;

  ReaderShelfStatus status = ReaderShelfStatus.initial;
  List<ReaderShelfBook> books = const <ReaderShelfBook>[];
  String? error;
  String? warning;
  bool editing = false;
  final Set<String> _selected = <String>{};

  bool get isLoggedIn => auth.isLoggedIn;

  Set<String> get selected => Set<String>.unmodifiable(_selected);

  bool isSelected(String bookId) => _selected.contains(bookId);

  bool get hasSelection => _selected.isNotEmpty;

  Future<void> load({bool silent = false}) async {
    final String? token = auth.userId;
    if (token == null) {
      status = ReaderShelfStatus.ready;
      books = const <ReaderShelfBook>[];
      error = null;
      warning = null;
      notifyListeners();
      return;
    }

    if (!silent) {
      status = ReaderShelfStatus.loading;
      error = null;
      notifyListeners();
    }

    try {
      final ReaderShelfResult result = await repository.loadShelf(token: token);
      books = result.books;
      warning = result.warning;
      error = null;
      status = ReaderShelfStatus.ready;
    } on ReaderUnauthorizedException catch (exception) {
      _handleError(exception.message);
    } on ReaderException catch (exception) {
      _handleError(exception.message);
    } catch (exception) {
      _handleError('加载失败：$exception');
    }
    notifyListeners();
  }

  void _handleError(String message) {
    if (books.isEmpty) {
      error = message;
      status = ReaderShelfStatus.error;
    } else {
      warning = message;
      status = ReaderShelfStatus.ready;
    }
  }

  Future<void> refresh() => load(silent: true);

  void consumeWarning() {
    warning = null;
  }

  void toggleEditing() {
    editing = !editing;
    _selected.clear();
    notifyListeners();
  }

  void toggleSelected(String bookId) {
    if (!_selected.remove(bookId)) {
      _selected.add(bookId);
    }
    notifyListeners();
  }

  Future<void> deleteSelected() async {
    if (_selected.isEmpty) return;
    final Set<String> ids = Set<String>.of(_selected);
    await repository.hideBooks(ids);
    books = books
        .where((ReaderShelfBook book) => !ids.contains(book.bookId))
        .toList(growable: false);
    _selected.clear();
    editing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
