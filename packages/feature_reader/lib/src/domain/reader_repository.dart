import '../data/models/reader_book.dart';
import '../data/models/reader_chapter.dart';
import '../data/models/reader_config.dart';
import '../data/models/reader_progress.dart';
import '../data/reader_api.dart';
import '../data/reader_chapter_cache.dart';
import '../data/reader_exceptions.dart';
import '../data/reader_storage.dart';

/// 书架加载结果：`warning` 非空时表示远端刷新失败、当前展示的是本地缓存。
class ReaderShelfResult {
  const ReaderShelfResult({required this.books, this.warning});

  final List<ReaderShelfBook> books;
  final String? warning;
}

/// 阅读领域仓储：对表现层屏蔽接口差异、本地合并与缓存细节。
class ReaderRepository {
  ReaderRepository({
    required this.api,
    required this.storage,
    required this.cache,
  });

  final ReaderApi api;
  final ReaderStorage storage;
  final ReaderChapterCache cache;

  // ---------------------------------------------------------------- 配置

  ReaderConfig readConfig() => storage.readConfig();

  Future<void> saveConfig(ReaderConfig config) => storage.writeConfig(config);

  // ---------------------------------------------------------------- 进度

  ReaderProgress? readProgress(String bookId) => storage.readProgress(bookId);

  Future<void> saveProgress(String bookId, ReaderProgress progress) =>
      storage.writeProgress(bookId, progress);

  /// 把阅读进度写回服务端（`ConfigureBook`，`OperateType=2`）。
  ///
  /// 服务端不回传页码，跨设备只能恢复到章节；本机仍以本地进度恢复页码。
  Future<void> reportProgress({
    required String token,
    required String bookId,
    required String chapterUrl,
    required int page,
  }) => api.updateProgress(
    token: token,
    bookId: bookId,
    chapterUrl: chapterUrl,
    page: page,
  );

  // ---------------------------------------------------------------- 书架

  /// 服务端书架 ∪ 本地阅读记录 − 本地隐藏集合。
  ///
  /// 远端失败时优先回落本地缓存；两者都为空才抛出异常。
  Future<ReaderShelfResult> loadShelf({required String token}) async {
    List<ReaderShelfBook> remote = const <ReaderShelfBook>[];
    String? warning;
    bool remoteLoaded = false;

    try {
      remote = await api.fetchShelf(token: token);
      remoteLoaded = true;
      if (storage.hasShelfCache) {
        final Set<String> previousIds = storage
            .readShelfCache()
            .map((book) => book.bookId)
            .toSet();
        final Set<String> hidden = storage.readHiddenBookIds();
        // 只恢复服务端从缺席变为存在的书，不撤销仍在服务端的本地移除。
        final Iterable<String> restored = remote
            .map((book) => book.bookId)
            .where((id) => hidden.contains(id) && !previousIds.contains(id));
        if (restored.isNotEmpty) await storage.unhideBooks(restored);
      }
      await storage.writeShelfCache(remote);
    } on ReaderException catch (error) {
      remote = storage.readShelfCache();
      final List<ReaderShelfBook> opened = storage.readOpenedBooks();
      if (remote.isEmpty && opened.isEmpty) {
        rethrow;
      }
      warning = error.message;
    }

    final Set<String> hidden = storage.readHiddenBookIds();
    final Map<String, ReaderShelfBook> merged = <String, ReaderShelfBook>{};
    for (final ReaderShelfBook book in remote) {
      if (hidden.contains(book.bookId)) continue;
      merged[book.bookId] = _withRemoteChapterName(book);
    }
    for (final ReaderShelfBook opened in storage.readOpenedBooks()) {
      if (hidden.contains(opened.bookId)) continue;
      final ReaderShelfBook? existing = merged[opened.bookId];
      if (existing == null && remoteLoaded) continue;
      merged[opened.bookId] = existing == null
          ? opened
          : _mergeBook(remote: existing, local: opened);
    }

    final List<ReaderShelfBook> books = merged.values.toList()
      ..sort(_sortByRecent);
    return ReaderShelfResult(books: books, warning: warning);
  }

  /// 服务端只回传 `ReadChapter`（章节 Url），用章节标题缓存还原展示名。
  ReaderShelfBook _withRemoteChapterName(ReaderShelfBook book) {
    final String? name = book.lastReadChapterName;
    if (name != null && name.isNotEmpty) return book;
    final String? url = book.lastReadChapterUrl;
    if (url == null || url.isEmpty) return book;
    final String? resolved = storage.readChapterTitle(book.bookId, url);
    return resolved == null
        ? book
        : book.copyWith(lastReadChapterName: resolved);
  }

  /// 服务端记录与本机记录取“更新时间更晚者”。
  ///
  /// 之前本地恒覆盖远端，导致网页端读到的进度永远无法出现在书架与阅读页。
  static ReaderShelfBook _mergeBook({
    required ReaderShelfBook remote,
    required ReaderShelfBook local,
  }) {
    final bool remoteHasPosition =
        remote.lastReadChapterUrl?.isNotEmpty ?? false;
    final DateTime? remoteAt = remote.updateTime;
    final DateTime? localAt = local.lastReadAt;
    final bool remoteWins =
        remoteHasPosition &&
        (localAt == null || (remoteAt != null && remoteAt.isAfter(localAt)));

    if (remoteWins) {
      // 远端进度更新时，`UpdateTime` 即最近一次阅读时间。
      return remote.copyWith(lastReadAt: remoteAt);
    }
    return remote.copyWith(
      lastReadChapterIndex: local.lastReadChapterIndex,
      lastReadChapterName: local.lastReadChapterName,
      lastReadChapterUrl: local.lastReadChapterUrl,
      lastReadAt: localAt,
    );
  }

  static int _sortByRecent(ReaderShelfBook a, ReaderShelfBook b) {
    final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final int byRead = (b.lastReadAt ?? epoch).compareTo(a.lastReadAt ?? epoch);
    if (byRead != 0) return byRead;
    final int byUpdate = (b.sortTime ?? epoch).compareTo(a.sortTime ?? epoch);
    if (byUpdate != 0) return byUpdate;
    return a.bookName.compareTo(b.bookName);
  }

  /// 记录“打开过”的书籍，重新打开会清除隐藏状态。
  Future<void> markOpened(
    ReaderShelfBook book, {
    int? chapterIndex,
    String? chapterName,
    String? chapterUrl,
  }) async {
    await storage.unhideBook(book.bookId);
    if (chapterUrl != null && chapterName != null) {
      await storage.saveChapterTitle(book.bookId, chapterUrl, chapterName);
    }
    await storage.saveOpenedBook(
      book.copyWith(
        lastReadAt: DateTime.now(),
        lastReadChapterIndex: chapterIndex,
        lastReadChapterName: chapterName,
        lastReadChapterUrl: chapterUrl,
      ),
    );
  }

  /// 打开阅读页时的书籍快照：本机记录与服务端缓存取更新更晚者。
  ReaderShelfBook? readBookSnapshot(String bookId) {
    final ReaderShelfBook? local = storage.readOpenedMap()[bookId];
    final ReaderShelfBook? cached = findCachedBook(bookId);
    if (local == null) return cached;
    if (cached == null) return local;
    return _mergeBook(remote: _withRemoteChapterName(cached), local: local);
  }

  /// 从书架缓存中查找书籍，用于深链进入时补全书名与服务端阅读位置。
  ReaderShelfBook? findCachedBook(String bookId) {
    for (final ReaderShelfBook book in storage.readShelfCache()) {
      if (book.bookId == bookId) return book;
    }
    return null;
  }

  Future<void> hideBooks(Iterable<String> bookIds) =>
      storage.hideBooks(bookIds);

  Future<void> restoreBook(String bookId) => storage.unhideBook(bookId);

  Set<String> readHiddenBookIds() => storage.readHiddenBookIds();

  // ---------------------------------------------------------------- 搜索

  List<String> readSearchHistory() => storage.readSearchHistory();

  Future<void> addSearchHistory(String keyword) async {
    await storage.addSearchHistory(keyword);
  }

  Future<void> clearSearchHistory() => storage.clearSearchHistory();

  Future<List<ReaderSearchBook>> searchBooks({
    required String token,
    required String keyword,
  }) async {
    final String trimmed = keyword.trim();
    if (trimmed.isEmpty) return const <ReaderSearchBook>[];
    final List<ReaderSearchBook> result = await api.searchBooks(
      token: token,
      keyword: trimmed,
    );
    await storage.addSearchHistory(trimmed);
    return result;
  }

  /// 把搜索结果加入书架。
  ///
  /// 服务端只认 `SourceId` + `BookUrl` 组合，缺一不可。
  Future<void> addBookToShelf({
    required String token,
    required ReaderSearchBook book,
  }) {
    if (!book.canAddToShelf) {
      throw const ReaderParseException('该书籍缺少来源信息，请换一本试试');
    }
    return api.addBookToShelf(
      token: token,
      sourceId: book.sourceId,
      bookUrl: book.bookUrl,
    );
  }

  // ---------------------------------------------------------------- 阅读

  Future<ReaderChaptersResult> loadChapters({
    required String token,
    required String bookId,
  }) async {
    final ReaderChaptersResult result = await api.fetchChapters(
      token: token,
      bookId: bookId,
    );
    // 缓存“章节 Url → 标题”，供书架把服务端 ReadChapter 还原成章节名。
    if (result.chapters.length != storage.readChapterTitles(bookId).length) {
      await storage.saveChapterTitles(bookId, <String, String>{
        for (final ReaderChapter chapter in result.chapters)
          chapter.chapterUrl: chapter.chapterName,
      });
    }
    return result;
  }

  /// 章节正文优先读缓存，避免上下章来回切换时重复请求。
  Future<ReaderChapterContent> loadChapter({
    required String token,
    required String bookId,
    required int chapterIndex,
    required String chapterUrl,
  }) async {
    final ReaderChapterContent? cached = cache.read(bookId, chapterIndex);
    if (cached != null) return cached;
    final ReaderChapterContent content = await api.fetchChapter(
      token: token,
      bookId: bookId,
      chapterIndex: chapterIndex,
      chapterUrl: chapterUrl,
    );
    await cache.write(content);
    return content;
  }
}
