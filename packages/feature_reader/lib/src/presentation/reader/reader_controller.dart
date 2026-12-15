import 'dart:async';

import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/reader_book.dart';
import '../../data/models/reader_chapter.dart';
import '../../data/models/reader_config.dart';
import '../../data/models/reader_progress.dart';
import '../../data/reader_exceptions.dart';
import '../../domain/reader_repository.dart';

enum ReaderStatus { initial, loading, ready, error, unauthorized }

/// 恢复点：首次进入某章时要跳到的页码 / 滚动偏移。
@immutable
class ReaderRestorePoint {
  const ReaderRestorePoint({
    required this.pageIndex,
    required this.scrollOffset,
  });

  final int pageIndex;
  final double scrollOffset;
}

/// 阅读器状态：目录、正文、进度恢复与阅读配置。
///
/// 表现层只通过本控制器读写状态，分页与滚动视图各自维护可视状态，
/// 进度统一回写到这里持久化。
class ReaderController extends ChangeNotifier {
  ReaderController({
    required this.repository,
    required this.auth,
    required this.bookId,
    this.initialChapterIndex,
  }) {
    _subscription = auth.changes.listen(_onAuthChanged);
  }

  final ReaderRepository repository;
  final AuthService auth;
  final String bookId;

  /// 深链指定的起始章节，只消费一次。
  int? initialChapterIndex;

  StreamSubscription<String?>? _subscription;
  Timer? _configTimer;
  Timer? _reportTimer;
  String? _reportedSignature;

  ReaderStatus status = ReaderStatus.initial;
  ReaderConfig config = const ReaderConfig();
  List<ReaderChapter> chapters = const <ReaderChapter>[];
  ReaderChapterContent? content;

  String? error;
  String? contentError;
  bool contentLoading = false;

  int _contentLoadId = 0;
  int _position = 0;
  int _pageIndex = 0;
  double _scrollOffset = 0;
  ReaderProgress? _restore;
  ReaderShelfBook? _openedBook;

  String get bookName {
    final String? name = _openedBook?.bookName;
    return (name == null || name.isEmpty) ? '阅读' : name;
  }

  bool get isLoggedIn => auth.isLoggedIn;

  int get chapterCount => chapters.length;

  int get currentPosition => _position;

  bool get hasPreviousChapter => _position > 0;

  bool get hasNextChapter => _position < chapters.length - 1;

  ReaderChapter? get currentChapter =>
      (_position >= 0 && _position < chapters.length)
      ? chapters[_position]
      : null;

  Future<void> initialize() async {
    final String? token = auth.userId;
    if (token == null) {
      _resetForUnauthorized();
      return;
    }

    status = ReaderStatus.loading;
    error = null;
    notifyListeners();

    config = repository.readConfig();
    // 本机记录与服务端缓存（含网页端进度）取更新更晚者。
    _openedBook = repository.readBookSnapshot(bookId);

    try {
      final ReaderChaptersResult result = await repository.loadChapters(
        token: token,
        bookId: bookId,
      );
      chapters = result.chapters;
      if (chapters.isEmpty) {
        throw const ReaderParseException('目录为空，暂无可读章节');
      }

      final ReaderProgress? progress = repository.readProgress(bookId);
      // 服务端记录的最近章节优先，本地进度只用于恢复页码/滚动位置。
      final String? startUrl =
          _openedBook?.lastReadChapterUrl ?? result.readChapterUrl;
      int position = 0;
      _restore = null;

      if (initialChapterIndex != null) {
        position = _positionOf(initialChapterIndex!);
        initialChapterIndex = null;
      } else {
        final int? recordedPosition = _positionOfUrl(startUrl);
        if (recordedPosition != null) {
          position = recordedPosition;
        } else if (progress != null) {
          position =
              _positionOfUrl(progress.chapterUrl) ??
              _positionOf(progress.chapterIndex);
        }
      }

      if (progress != null) {
        final ReaderChapter selected = chapters[position];
        final bool sameChapter =
            (progress.chapterUrl != null && progress.chapterUrl!.isNotEmpty)
            ? progress.chapterUrl == selected.chapterUrl
            : progress.chapterIndex == selected.chapterIndex;
        if (sameChapter) {
          _restore = progress;
          _pageIndex = progress.pageIndex;
          _scrollOffset = progress.scrollOffset;
        }
      }

      _position = position;
      status = ReaderStatus.ready;
      notifyListeners();
      await _loadContent();
    } on ReaderUnauthorizedException catch (exception) {
      status = ReaderStatus.unauthorized;
      error = exception.message;
      notifyListeners();
    } on ReaderException catch (exception) {
      status = ReaderStatus.error;
      error = exception.message;
      notifyListeners();
    } catch (exception) {
      status = ReaderStatus.error;
      error = '加载失败：$exception';
      notifyListeners();
    }
  }

  Future<void> retry() async {
    if (status == ReaderStatus.error || status == ReaderStatus.unauthorized) {
      await initialize();
      return;
    }
    if (content == null) {
      await _loadContent();
    }
  }

  Future<bool> goToPosition(int position) async {
    if (chapters.isEmpty || contentLoading) return false;
    final int target = position.clamp(0, chapters.length - 1);
    if (target == _position && content != null) return true;
    return _loadContent(targetPosition: target);
  }

  Future<bool> nextChapter() async {
    if (!hasNextChapter) return false;
    return goToPosition(_position + 1);
  }

  Future<bool> previousChapter() async {
    if (!hasPreviousChapter) return false;
    return goToPosition(_position - 1);
  }

  /// 记录当前页 / 滚动偏移，供进度恢复与服务端同步。
  Future<void> saveReadingProgress({
    int? pageIndex,
    double? scrollOffset,
  }) async {
    if (pageIndex != null) _pageIndex = pageIndex;
    if (scrollOffset != null) _scrollOffset = scrollOffset;
    await _persistProgress();
    _scheduleReport();
  }

  /// 首次进入某章时消费一次恢复点，之后不再重复恢复。
  ReaderRestorePoint? restorePointFor(ReaderChapter chapter) {
    final ReaderProgress? restore = _restore;
    if (restore == null) return null;
    final String? url = restore.chapterUrl;
    final bool matches = (url != null && url.isNotEmpty)
        ? url == chapter.chapterUrl
        : restore.chapterIndex == chapter.chapterIndex;
    if (!matches) return null;
    return ReaderRestorePoint(
      pageIndex: restore.pageIndex,
      scrollOffset: restore.scrollOffset,
    );
  }

  void clearRestore() {
    _restore = null;
  }

  void updateConfig(ReaderConfig next) {
    config = next.normalized();
    notifyListeners();
    _configTimer?.cancel();
    _configTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(repository.saveConfig(config));
    });
  }

  Future<bool> _loadContent({int? targetPosition}) async {
    if (contentLoading) return false;
    final String? token = auth.userId;
    final int position = targetPosition ?? _position;
    final ReaderChapter? chapter = position < chapters.length
        ? chapters[position]
        : null;
    if (token == null) {
      _resetForUnauthorized();
      return false;
    }
    if (chapter == null) return false;

    contentLoading = true;
    contentError = null;
    final int loadId = ++_contentLoadId;
    notifyListeners();

    try {
      final ReaderChapterContent loaded = await repository.loadChapter(
        token: token,
        bookId: bookId,
        chapterIndex: chapter.chapterIndex,
        chapterUrl: chapter.chapterUrl,
      );
      if (loadId != _contentLoadId) return false;
      // 仅在目标正文可用时提交切章，失败仍留在原章。
      if (position != _position) {
        _position = position;
        _pageIndex = 0;
        _scrollOffset = 0;
        _restore = null;
      }
      content = loaded;
    } on ReaderUnauthorizedException catch (exception) {
      if (loadId != _contentLoadId) return false;
      contentLoading = false;
      status = ReaderStatus.unauthorized;
      error = exception.message;
      notifyListeners();
      return false;
    } on ReaderException catch (exception) {
      if (loadId != _contentLoadId) return false;
      contentLoading = false;
      contentError = exception.message;
      notifyListeners();
      return false;
    } catch (exception) {
      if (loadId != _contentLoadId) return false;
      contentLoading = false;
      contentError = '章节加载失败：$exception';
      notifyListeners();
      return false;
    }
    contentLoading = false;
    notifyListeners();
    _markOpened(chapter);
    // 保存进度不阻塞新一章的交互，也不把写入失败当成正文加载失败。
    unawaited(_persistProgress().catchError((Object _) {}));
    unawaited(_reportProgress());
    return true;
  }

  Future<void> _persistProgress() async {
    final ReaderChapter? chapter = currentChapter;
    if (chapter == null) return;
    await repository.saveProgress(
      bookId,
      ReaderProgress(
        chapterIndex: chapter.chapterIndex,
        chapterUrl: chapter.chapterUrl,
        pageIndex: _pageIndex,
        scrollOffset: _scrollOffset,
        mode: config.pageMode,
        updatedAt: DateTime.now(),
      ),
    );
  }

  void _markOpened(ReaderChapter chapter) {
    final String name = bookName;
    final ReaderShelfBook base =
        _openedBook ?? ReaderShelfBook(bookId: bookId, bookName: name);
    // 保留封面、类型、服务端更新时间等字段，避免本地记录退化成裸数据。
    final ReaderShelfBook book = base.copyWith(bookName: name);
    _openedBook = book;
    unawaited(
      repository.markOpened(
        book,
        chapterIndex: chapter.chapterIndex,
        chapterName: chapter.chapterName,
        chapterUrl: chapter.chapterUrl,
      ),
    );
  }

  /// 上报服务端进度；相同章节 + 页码只上报一次，失败后下次变化会重试。
  Future<void> _reportProgress() async {
    final String? token = auth.userId;
    final ReaderChapter? chapter = currentChapter;
    if (token == null || chapter == null) return;
    final String signature = '${chapter.chapterUrl}|$_pageIndex';
    if (signature == _reportedSignature) return;
    _reportedSignature = signature;
    try {
      await repository.reportProgress(
        token: token,
        bookId: bookId,
        chapterUrl: chapter.chapterUrl,
        page: _pageIndex + 1,
      );
    } catch (_) {
      // 进度上报失败不打断阅读。
      _reportedSignature = null;
    }
  }

  /// 翻页 / 滚动较频繁，去抖后再上报。
  void _scheduleReport() {
    _reportTimer?.cancel();
    _reportTimer = Timer(const Duration(seconds: 6), () {
      _reportTimer = null;
      unawaited(_reportProgress());
    });
  }

  int? _positionOfUrl(String? chapterUrl) {
    if (chapterUrl == null || chapterUrl.isEmpty) return null;
    final int found = chapters.indexWhere(
      (ReaderChapter chapter) => chapter.chapterUrl == chapterUrl,
    );
    return found >= 0 ? found : null;
  }

  int _positionOf(int chapterIndex) {
    final int found = chapters.indexWhere(
      (ReaderChapter chapter) => chapter.chapterIndex == chapterIndex,
    );
    if (found >= 0) return found;
    if (chapterIndex >= 0 && chapterIndex < chapters.length) {
      return chapterIndex;
    }
    return 0;
  }

  void _resetForUnauthorized() {
    ++_contentLoadId;
    status = ReaderStatus.unauthorized;
    chapters = const <ReaderChapter>[];
    content = null;
    contentLoading = false;
    error = null;
    contentError = null;
    notifyListeners();
  }

  void _onAuthChanged(String? userId) {
    if (userId == null) {
      _resetForUnauthorized();
      return;
    }
    if (status == ReaderStatus.unauthorized || status == ReaderStatus.error) {
      unawaited(initialize());
    }
  }

  @override
  void dispose() {
    ++_contentLoadId;
    _subscription?.cancel();
    _reportTimer?.cancel();
    _reportTimer = null;
    unawaited(_reportProgress());
    if (_configTimer?.isActive ?? false) {
      _configTimer!.cancel();
      unawaited(repository.saveConfig(config));
    }
    super.dispose();
  }
}
