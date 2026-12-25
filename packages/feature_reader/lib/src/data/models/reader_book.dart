import '../reader_json.dart';

/// 书架条目：`GET GetBookShelfList` 返回项。
///
/// `bookId` 即服务端 `BookShelfId`（书架记录主键），也是阅读路由参数。
class ReaderShelfBook {
  const ReaderShelfBook({
    required this.bookId,
    required this.bookName,
    this.author = '',
    this.noteUrl,
    this.typeId = 0,
    this.lastReadChapterIndex,
    this.lastReadChapterName,
    this.lastReadChapterUrl,
    this.lastReadAt,
    this.updateTime,
  });

  static const String fallbackCoverUrl = String.fromEnvironment(
    'READER_FALLBACK_COVER_URL',
  );

  final String bookId;
  final String bookName;
  final String author;
  final String? noteUrl;
  final int typeId;
  final int? lastReadChapterIndex;
  final String? lastReadChapterName;
  final String? lastReadChapterUrl;
  final DateTime? lastReadAt;
  final DateTime? updateTime;

  String get coverUrl =>
      (noteUrl == null || noteUrl!.isEmpty) ? fallbackCoverUrl : noteUrl!;

  DateTime? get sortTime => updateTime;

  factory ReaderShelfBook.fromJson(Map<String, dynamic> json) {
    return ReaderShelfBook(
      bookId: '${readerAsInt(json['BookShelfId'] ?? json['book_shelf_id'])}',
      bookName: readerAsString(
        json['NoteTitle'] ?? json['note_title'] ?? json['bookName'],
        fallback: '未命名书籍',
      ),
      author: readerAsString(
        json['BookAuthor'] ?? json['book_author'] ?? json['author'],
      ),
      noteUrl: readerAsNullableString(json['NoteUrl'] ?? json['note_url']),
      typeId: readerAsInt(json['BookType'] ?? json['type_id']),
      lastReadChapterIndex: json['last_read_chapter_index'] == null
          ? null
          : readerAsInt(json['last_read_chapter_index']),
      lastReadChapterName: readerAsNullableString(
        json['ReadChapterTitle'] ??
            json['read_chapter_title'] ??
            json['last_read_chapter_name'],
      ),
      lastReadChapterUrl: readerAsNullableString(
        json['ReadChapter'] ?? json['read_chapter'] ?? json['last_read_chapter_url'],
      ),
      // 本地“打开过”记录依赖它按阅读时间排序与合并，必须回读。
      lastReadAt: _parseTime(json['last_read_at'] ?? json['lastReadAt']),
      updateTime: _parseTime(json['UpdateTime'] ?? json['update_time']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'BookShelfId': bookId,
        'NoteTitle': bookName,
        'BookAuthor': author,
        'NoteUrl': noteUrl,
        'BookType': typeId,
        'last_read_chapter_index': lastReadChapterIndex,
        'last_read_chapter_name': lastReadChapterName,
        'last_read_chapter_url': lastReadChapterUrl,
        'last_read_at': lastReadAt?.toIso8601String(),
        'UpdateTime': updateTime?.toIso8601String(),
      };

  ReaderShelfBook copyWith({
    String? bookId,
    String? bookName,
    String? author,
    String? noteUrl,
    int? typeId,
    int? lastReadChapterIndex,
    String? lastReadChapterName,
    String? lastReadChapterUrl,
    DateTime? lastReadAt,
    DateTime? updateTime,
  }) {
    return ReaderShelfBook(
      bookId: bookId ?? this.bookId,
      bookName: bookName ?? this.bookName,
      author: author ?? this.author,
      noteUrl: noteUrl ?? this.noteUrl,
      typeId: typeId ?? this.typeId,
      lastReadChapterIndex: lastReadChapterIndex ?? this.lastReadChapterIndex,
      lastReadChapterName: lastReadChapterName ?? this.lastReadChapterName,
      lastReadChapterUrl: lastReadChapterUrl ?? this.lastReadChapterUrl,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      updateTime: updateTime ?? this.updateTime,
    );
  }

  static DateTime? _parseTime(Object? value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }
}

/// 搜索结果：`GET SearchBooks?bookTitle=` 返回项。
///
/// 服务端搜索结果的 `Id` / `BookId` 均为空，真正标识一本待入库书籍的是
/// `SourceId`（数据源）+ `BookUrl`（详情页地址），加入书架必须带这两个字段。
class ReaderSearchBook {
  const ReaderSearchBook({
    required this.bookName,
    required this.sourceId,
    required this.bookUrl,
    this.bookId = '',
    this.author = '',
    this.bookType = '',
    this.sourceName = '',
    this.typeId = 0,
    this.noteUrl,
  });

  final String bookId;
  final String bookName;
  final String author;
  final String bookType;
  final String sourceName;
  final int sourceId;
  final String bookUrl;
  final int typeId;
  final String? noteUrl;

  /// 搜索结果没有封面，统一使用占位图。
  String get displayCoverUrl => ReaderShelfBook.fallbackCoverUrl;

  /// 是否具备加入书架的必要条件。
  bool get canAddToShelf => sourceId > 0 && bookUrl.isNotEmpty;

  factory ReaderSearchBook.fromJson(Map<String, dynamic> json) {
    return ReaderSearchBook(
      bookId: '${readerAsInt(json['Id'] ?? json['id'])}',
      bookName: readerAsString(
        json['BookTitle'] ?? json['book_title'] ?? json['bookName'],
        fallback: '未命名书籍',
      ),
      author: readerAsString(
        json['BookAuthor'] ?? json['book_author'] ?? json['author'],
      ),
      bookType: readerAsString(json['BookType'] ?? json['book_type']),
      sourceName: readerAsString(
        json['SourceName'] ?? json['source_name'] ?? json['WebSiteName'],
      ),
      sourceId: readerAsInt(
        json['SourceId'] ?? json['source_id'] ?? json['WebSiteId'],
      ),
      bookUrl: readerAsString(json['BookUrl'] ?? json['book_url']),
      typeId: readerAsInt(json['BookType'] ?? json['type_id']),
      noteUrl: readerAsNullableString(json['NoteUrl'] ?? json['note_url']),
    );
  }
}
