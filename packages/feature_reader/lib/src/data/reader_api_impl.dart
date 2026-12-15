import 'package:business_api/business_api.dart';

import 'models/reader_book.dart';
import 'models/reader_chapter.dart';
import 'reader_api.dart';
import 'reader_api_client.dart';
import 'reader_exceptions.dart';
import 'reader_json.dart';
import 'reader_text_cleaner.dart';

/// 小说阅读后端接口实现。
class ReaderApiImpl implements ReaderApi {
  ReaderApiImpl({ReaderApiClient? client})
      : _client = client ?? ReaderApiClient();

  static const String _prefixKey = 'READER_API_PREFIX';
  static final String _prefix = requireApiRoutePrefix(
    _prefixKey,
    const String.fromEnvironment(_prefixKey),
    ReaderNetworkException.new,
  );

  final ReaderApiClient _client;

  @override
  Future<List<ReaderShelfBook>> fetchShelf({required String token}) async {
    final Object? data = await _client.getData(
      '$_prefix/GetBookShelfList',
      token: token,
      query: <String, String>{'userToken': token},
    );
    final List<ReaderShelfBook> books = _items(data)
        .map(ReaderShelfBook.fromJson)
        .where((ReaderShelfBook book) => book.bookId != '0' && book.bookId.isNotEmpty)
        .toList(growable: false);
    return books;
  }

  @override
  Future<List<ReaderSearchBook>> searchBooks({
    required String token,
    required String keyword,
  }) async {
    final Object? data = await _client.getData(
      '$_prefix/SearchBooks',
      token: token,
      query: <String, String>{'bookTitle': keyword},
    );
    return _items(data)
        .map(ReaderSearchBook.fromJson)
        .where((ReaderSearchBook book) => book.canAddToShelf)
        .toList(growable: false);
  }

  @override
  Future<void> addBookToShelf({
    required String token,
    required int sourceId,
    required String bookUrl,
  }) async {
    await _client.postData(
      '$_prefix/AddBookToShelf',
      token: token,
      body: <String, dynamic>{
        'UserToken': token,
        'SourceId': sourceId,
        'BookUrl': bookUrl,
      },
    );
  }

  @override
  Future<ReaderChaptersResult> fetchChapters({
    required String token,
    required String bookId,
  }) async {
    final Object? data = await _client.getData(
      '$_prefix/GetBookChapters',
      token: token,
      query: <String, String>{'bookShelfId': bookId},
    );

    final Map<String, dynamic> map = readerAsMap(data) ?? const <String, dynamic>{};
    // 服务端按正序返回（第一章在前），保持原顺序即可，不要反转。
    final List<ReaderChapter> chapters = <ReaderChapter>[];
    for (final dynamic item in _containers(map['Chapters'] ?? map['chapters'] ?? data)) {
      final Map<String, dynamic>? json = readerAsMap(item);
      if (json == null) continue;
      final ReaderChapter chapter = ReaderChapter.fromJson(json, chapters.length);
      if (chapter.chapterUrl.isEmpty) continue;
      chapters.add(chapter);
    }

    return ReaderChaptersResult(
      chapters: chapters,
      readChapterUrl: readerAsNullableString(
        map['ReadChapter'] ?? map['read_chapter'],
      ),
    );
  }

  @override
  Future<void> updateProgress({
    required String token,
    required String bookId,
    required String chapterUrl,
    required int page,
  }) async {
    final int shelfId = readerAsInt(bookId);
    if (shelfId <= 0 || chapterUrl.isEmpty) return;
    await _client.postData(
      '$_prefix/ConfigureBook',
      token: token,
      body: <String, dynamic>{
        'bookShelfId': shelfId,
        'operateType': 2,
        // 服务端仅在非空时写入章节、在 > 0 时写入页码。
        'readChapter': chapterUrl,
        'readPage': page < 1 ? 1 : page,
      },
    );
  }

  @override
  Future<ReaderChapterContent> fetchChapter({
    required String token,
    required String bookId,
    required int chapterIndex,
    required String chapterUrl,
  }) async {
    final Object? data = await _client.getData(
      '$_prefix/GetChapterContent',
      token: token,
      query: <String, String>{
        'bookShelfId': bookId,
        'chapterUrl': chapterUrl,
      },
    );

    String rawText;
    String chapterName;
    if (data is String) {
      rawText = data;
      chapterName = '';
    } else {
      final Map<String, dynamic> map =
          readerAsMap(data) ?? const <String, dynamic>{};
      rawText = readerAsString(
        map['Content'] ?? map['content'] ?? map['Text'],
      );
      chapterName = readerAsString(
        map['ChapterTitle'] ?? map['chapter_title'] ?? map['Title'],
      );
    }

    if (rawText.trim().isEmpty) {
      throw const ReaderParseException('章节内容为空，请稍后重试');
    }

    return ReaderChapterContent(
      bookId: bookId,
      chapterIndex: chapterIndex,
      chapterUrl: chapterUrl,
      chapterName: chapterName,
      paragraphs: ReaderTextCleaner.toParagraphs(rawText),
      rawText: rawText,
    );
  }

  /// 从 `Data` 中取出对象数组，兼容 `Data` 直接是数组或包一层常见字段。
  List<Map<String, dynamic>> _items(Object? data) {
    if (data is List) {
      return data
          .map(readerAsMap)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }
    final Map<String, dynamic>? map = readerAsMap(data);
    if (map == null) return const <Map<String, dynamic>>[];
    return _containers(map);
  }

  List<Map<String, dynamic>> _containers(Object? data) {
    if (data is List) {
      return data
          .map(readerAsMap)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }
    final Map<String, dynamic>? map = readerAsMap(data);
    if (map == null) return const <Map<String, dynamic>>[];
    for (final String key in const <String>[
      'Books',
      'books',
      'Items',
      'items',
      'List',
      'list',
      'Records',
      'records',
      'Chapters',
      'chapters',
      'Data',
      'data',
    ]) {
      final Object? value = map[key];
      if (value is List) {
        return value
            .map(readerAsMap)
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
      }
    }
    return const <Map<String, dynamic>>[];
  }
}
