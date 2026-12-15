import 'models/reader_book.dart';
import 'models/reader_chapter.dart';

/// 小说阅读接口契约。
abstract interface class ReaderApi {
  /// 书架：`GET GetBookShelfList?userToken=`
  Future<List<ReaderShelfBook>> fetchShelf({required String token});

  /// 搜索：`GET SearchBooks?bookTitle=`
  Future<List<ReaderSearchBook>> searchBooks({
    required String token,
    required String keyword,
  });

  /// 加入书架：`POST AddBookToShelf`
  ///
  /// 实测 body 必须为 `{UserToken, SourceId, BookUrl}`，
  /// 传 `WebsiteId/BookId` 会被拒绝（SourceId 与 BookUrl 不能为空）。
  Future<void> addBookToShelf({
    required String token,
    required int sourceId,
    required String bookUrl,
  });

  /// 目录：`GET GetBookChapters?bookShelfId=`
  Future<ReaderChaptersResult> fetchChapters({
    required String token,
    required String bookId,
  });

  /// 上报阅读进度：`POST ConfigureBook`（`OperateType=2`）
  ///
  /// 服务端以 `ReadChapter`（章节 URL）+ `ReadPage`（页码，需 > 0）记录进度，
  /// 并顺带把书架记录置为“在读”。这是书架与网页端进度的唯一同步通道。
  Future<void> updateProgress({
    required String token,
    required String bookId,
    required String chapterUrl,
    required int page,
  });

  /// 正文：`GET GetChapterContent?bookShelfId=&chapterUrl=`
  Future<ReaderChapterContent> fetchChapter({
    required String token,
    required String bookId,
    required int chapterIndex,
    required String chapterUrl,
  });
}
